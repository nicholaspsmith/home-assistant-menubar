// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith

import AppKit
import HomesteadCore
import Network
import os

enum ConnectionState: Equatable {
    case unconfigured
    case connecting
    case connected
    case unreachable(String)
    case authFailed
}

/// Everything the menu and the icon draw from.
struct Snapshot {
    var connection: ConnectionState = .unconfigured
    /// The address the connection went through, while connected: the
    /// home-network one or the server one.
    var route: ServerRoute?
    var dashboards: [DashboardListing] = []
    var selected: DashboardListing?
    var groups: [DeviceGroup] = []
    var states: [String: EntityState] = [:]
    /// How this Home Assistant writes temperatures, from its own config.
    var temperatureUnit: String = "°"
    /// Every `weather.*` entity, for Preferences ▸ Weather, with the one the
    /// icon follows (nil when there is none, or weather is turned off).
    var weatherEntities: [(id: String, name: String)] = []
    var weatherEntity: String?
    var weather: WeatherReport?
    /// The scripts that ask for input when run, by object id: their rows
    /// open a form instead of running straight away.
    var scriptFields: [String: [ScriptField]] = [:]
    /// Where the house is and its clock, from Home Assistant's config: what
    /// an automation's next run is worked out in.
    var sunLocation: SunLocation?
    var houseTimeZone: TimeZone?
    /// The scheduled triggers of each automation on the dashboard, by entity
    /// id. Missing until read; empty for one that waits on events instead.
    var automationTriggers: [String: [ScheduleTrigger]] = [:]

    var lightsOn: Int {
        groups.flatMap(\.devices)
            .filter { $0.kind == .light }
            .filter { states[$0.entityId]?.isOn == true }
            .count
    }

    var anyFanOn: Bool {
        groups.flatMap(\.devices)
            .contains { $0.kind == .fan && states[$0.entityId]?.isOn == true }
    }
}

/// Owns the connection and the state behind the menu: connect, list
/// dashboards, load the selected one's config, subscribe to exactly its
/// entities, and keep all of that current across drops.
@MainActor
final class AppModel {
    private let settings: Settings
    private let log = Logger(subsystem: "com.nicholaspsmith.Homestead", category: "model")

    private var client: HAClient?
    private var store = StateStore()
    private var refs: [DeviceRef] = []
    private var subscriptionId: Int?
    private var reconnectAttempt = 0
    private var reconnectTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    private var pathMonitor: NWPathMonitor?
    private var wakeObserver: NSObjectProtocol?
    /// An in-flight ping after a network change or wake, so a burst of path
    /// updates sends one.
    private var livenessCheck: Task<Void, Never>?
    /// Every dashboard Home Assistant reports, before the visibility filter —
    /// the Dashboards window needs the full list to tick from.
    private(set) var allDashboards: [DashboardListing] = []
    /// Per-entity in-flight level call, so a drag sends one call at a time.
    private var levelInFlight: Set<String> = []
    private var levelQueued: [String: Double] = [:]
    private var colorQueued: [String: (red: Int, green: Int, blue: Int)] = [:]
    private var warmthQueued: [String: Double] = [:]
    /// Set while a dashboard's first state snapshot is outstanding. Until it
    /// lands, the rows on screen belong to the *previous* dashboard, so its
    /// entities must rebuild the menu rather than be patched into rows that do
    /// not exist.
    private var awaitingFirstSnapshot = false
    /// The weather entities and `sun.sun`, on a subscription of their own so
    /// switching dashboards does not take the weather with it.
    private var skyStore = StateStore()
    private var skySubscriptionId: Int?
    private var weatherIds: [String] = []
    /// The followed entity's hourly forecast, on one more subscription: where
    /// the rain's intensity comes from. Nil until it arrives, or when the
    /// provider has none.
    private var forecastEntity: String?
    private var forecastSubscriptionId: Int?
    private var hourly: [JSONValue]?
    /// A pending re-read of the scripts' fields after Home Assistant
    /// re-registers one (a script reload does), so a burst is read once.
    private var scriptFieldsReload: Task<Void, Never>?
    /// A pending re-read of the automations' triggers after Home Assistant
    /// reloads them.
    private var automationReload: Task<Void, Never>?

    private(set) var snapshot = Snapshot()
    var onSnapshotChange: ((Snapshot) -> Void)?
    var onEntitiesChanged: ((Set<String>) -> Void)?
    /// The weather changed. Only the icon shows it, so this redraws that and
    /// leaves an open menu alone.
    var onWeatherChange: (() -> Void)?

    init(settings: Settings) {
        self.settings = settings
    }

    func start() {
        startPathMonitor()
        watchForWake()
        reloadConfiguration()
    }

    /// Called at launch and whenever the Connection window saves.
    func reloadConfiguration() {
        reconnectTask?.cancel()
        reconnectTask = nil
        refreshTask?.cancel()
        refreshTask = nil
        reconnectAttempt = 0
        let old = client
        client = nil
        subscriptionId = nil
        skySubscriptionId = nil
        forecastEntity = nil
        forecastSubscriptionId = nil
        hourly = nil
        store.reset()
        skyStore.reset()
        Task { await old?.disconnect() }

        let routes = ServerRoute.candidates(server: settings.haURL, homeNetwork: settings.homeNetworkURL)
        guard !routes.isEmpty else {
            update {
                $0.connection = .unconfigured
                $0.route = nil
            }
            return
        }

        // Reading the Keychain can block on a password prompt (every local
        // build is a new binary to it), so it happens off the main thread:
        // the icon and menu stay up, showing Connecting…, until it is answered.
        update { $0.connection = .connecting }
        refreshTask = Task {
            guard let stored = await TokenStore.loadInBackground() else {
                guard !Task.isCancelled else { return }
                refreshTask = nil
                update { $0.connection = .unconfigured }
                return
            }
            guard !Task.isCancelled else { return }
            var credentials = HACredentials.decode(stored: stored)
            var failure = "Home Assistant did not answer"

            // The home-network address first, then the server address: the
            // first that answers wins. Both are the same server, so a token
            // refreshed through one works on the other.
            for route in routes {
                do {
                    // The access token lasts 30 minutes; every (re)connect past
                    // that trades the refresh token for a new one first.
                    if credentials.needsRefresh(now: Date()), let refreshToken = credentials.refreshToken {
                        var request = HAAuth.refreshRequest(base: route.base, refreshToken: refreshToken)
                        request.timeoutInterval = route.handshakeTimeout
                        let data = try await HAAuth.send(request)
                        let fresh = try HAAuth.credentials(fromTokenResponse: data, now: Date(),
                                                           keepingRefreshToken: refreshToken)
                        let encoded = fresh.encoded()
                        await Task.detached { try? TokenStore.setToken(encoded) }.value
                        credentials = fresh
                    }
                    // A newer reload (Sign Out, a new sign-in) owns the connection now.
                    guard !Task.isCancelled else { return }
                    let client = try await open(route, token: credentials.accessToken)
                    guard self.client === client else { return }
                    refreshTask = nil
                    connected(client, via: route)
                    return
                } catch is CancellationError {
                    return
                } catch HAAuthError.rejected {
                    log.error("refresh token rejected — sign in again")
                    update { $0.connection = .authFailed }
                    return
                } catch HAClientError.authInvalid {
                    update { $0.connection = .authFailed }
                    return
                } catch {
                    guard !Task.isCancelled else { return }
                    let which = route.isHomeNetwork ? "home network" : "server address"
                    log.notice("\(which, privacy: .public) unreachable: \(error.localizedDescription, privacy: .public)")
                    failure = error.localizedDescription
                }
            }
            refreshTask = nil
            handleDrop(reason: failure)
        }
    }

    func retryNow() {
        reconnectAttempt = 0
        reloadConfiguration()
    }

    func select(dashboard: DashboardListing) {
        settings.selectedDashboardPath = dashboard.urlPath ?? ""
        update { $0.selected = dashboard }
        Task {
            await loadDashboardLoggingErrors(dashboard)
            await loadScriptFields()
        }
    }

    /// The Dashboards window changed which dashboards are offered.
    func refreshVisibleDashboards() {
        let listings = settings.visible(from: allDashboards)
        let selected = listings.contains { $0.urlPath == snapshot.selected?.urlPath }
            ? snapshot.selected
            : settings.defaultDashboard(from: listings)
        update {
            $0.dashboards = listings
            $0.selected = selected
        }
        // Hiding the dashboard you were on moves you to another one.
        if let selected, selected.urlPath != snapshot.selected?.urlPath || snapshot.groups.isEmpty {
            Task { await loadDashboardLoggingErrors(selected) }
        }
    }

    func setShowSensors(_ on: Bool) {
        settings.showSensors = on
        rebuildGroups()
    }

    func state(for entityId: String) -> EntityState? { store[entityId] }

    /// `sun.sun`, whose next sunrise and sunset are what sun triggers fire at.
    var sunState: EntityState? { skyStore["sun.sun"] }

    // MARK: - Actions

    func toggle(_ device: Device, on: Bool) {
        guard let call = ServiceCall.toggle(device, on: on) else { return }
        Task { await perform(call, revertEntity: device.entityId) }
    }

    /// Slider drags fire continuously; at most one call per entity is in flight
    /// and only the newest value waits behind it, so a drag cannot queue fifty
    /// stale commands.
    func setLevel(_ device: Device, fraction: Double) {
        guard ServiceCall.setLevel(device, fraction: fraction, state: store[device.entityId]) != nil else { return }
        if levelInFlight.contains(device.entityId) {
            levelQueued[device.entityId] = fraction
            return
        }
        levelInFlight.insert(device.entityId)
        Task { await sendLevel(device, fraction: fraction) }
    }

    private func sendLevel(_ device: Device, fraction: Double) async {
        defer {
            if let next = levelQueued.removeValue(forKey: device.entityId) {
                Task { await sendLevel(device, fraction: next) }
            } else {
                levelInFlight.remove(device.entityId)
            }
        }
        guard let call = ServiceCall.setLevel(device, fraction: fraction, state: store[device.entityId]) else { return }
        await perform(call, revertEntity: nil)
    }

    /// The colour panel fires continuously while the wheel is dragged, so this
    /// shares the level path's one-in-flight-plus-latest coalescing: the bulb
    /// cannot keep up with every intermediate colour, and stale ones arriving
    /// late would fight the final choice.
    func setColor(_ device: Device, red: Int, green: Int, blue: Int) {
        guard ServiceCall.setColor(device, red: red, green: green, blue: blue) != nil else { return }
        let key = "color:" + device.entityId
        if levelInFlight.contains(key) {
            colorQueued[device.entityId] = (red, green, blue)
            return
        }
        levelInFlight.insert(key)
        Task { await sendColor(device, red: red, green: green, blue: blue) }
    }

    private func sendColor(_ device: Device, red: Int, green: Int, blue: Int) async {
        defer {
            if let next = colorQueued.removeValue(forKey: device.entityId) {
                Task { await sendColor(device, red: next.red, green: next.green, blue: next.blue) }
            } else {
                levelInFlight.remove("color:" + device.entityId)
            }
        }
        guard let call = ServiceCall.setColor(device, red: red, green: green, blue: blue) else { return }
        await perform(call, revertEntity: nil)
    }

    /// Transport is a single tap, not a drag: no coalescing to do.
    func transport(_ device: Device, _ control: ServiceCall.Transport) {
        guard let call = ServiceCall.transport(device, control) else { return }
        Task { await perform(call, revertEntity: nil) }
    }

    func press(_ device: Device) {
        guard let call = ServiceCall.press(device) else { return }
        Task { await perform(call, revertEntity: nil) }
    }

    /// Lock or unlock — whichever the lock is not. The row asks before an
    /// unlock; by here it has been confirmed.
    func lock(_ device: Device, _ action: LockControl.Action) {
        guard let call = ServiceCall.lock(device, action) else { return }
        Task { await perform(call, revertEntity: device.entityId) }
    }

    func selectOption(_ device: Device, _ option: String) {
        guard let call = ServiceCall.selectOption(device, option) else { return }
        Task { await perform(call, revertEntity: device.entityId) }
    }

    /// Runs a script with the values from its form. Throws, rather than
    /// logging like the menu's controls, so the form can show the failure and
    /// stay open. Only the script and how many values it was given are
    /// logged — never the values: one of them can be a door code.
    func runScript(objectId: String, data: [String: JSONValue]) async throws {
        guard let client else { throw HAClientError.notConnected }
        let call = ServiceCall.runScript(objectId: objectId, data: data)
        do {
            _ = try await client.send(call.commandPayload)
            log.info("script.\(objectId, privacy: .private) ran with \(data.count, privacy: .public) fields")
        } catch {
            log.error("script.\(objectId, privacy: .private) with \(data.count, privacy: .public) fields failed: \(String(describing: error), privacy: .public)")
            throw error
        }
    }

    func moveCover(_ device: Device, _ motion: ServiceCall.CoverMotion) {
        guard let call = ServiceCall.cover(device, motion) else { return }
        Task { await perform(call, revertEntity: nil) }
    }

    /// The target row collects arrow presses before calling this, so there is
    /// nothing to coalesce here.
    func setTargets(_ device: Device, _ targets: ThermostatTargets) {
        guard let call = ServiceCall.setTargets(device, targets) else { return }
        Task { await perform(call, revertEntity: device.entityId) }
    }

    func setHVACMode(_ device: Device, _ mode: String) {
        guard let call = ServiceCall.setHVACMode(device, mode) else { return }
        Task { await perform(call, revertEntity: device.entityId) }
    }

    /// Warmth, driven from a slider, so coalesced like the others.
    func setColorTemperature(_ device: Device, fraction: Double) {
        let kelvin = ColorTemperatureRange(state: store[device.entityId]).kelvin(at: fraction)
        guard ServiceCall.setColorTemperature(device, kelvin: kelvin) != nil else { return }
        let key = "warmth:" + device.entityId
        if levelInFlight.contains(key) {
            warmthQueued[device.entityId] = fraction
            return
        }
        levelInFlight.insert(key)
        Task { await sendWarmth(device, fraction: fraction) }
    }

    private func sendWarmth(_ device: Device, fraction: Double) async {
        defer {
            if let next = warmthQueued.removeValue(forKey: device.entityId) {
                Task { await sendWarmth(device, fraction: next) }
            } else {
                levelInFlight.remove("warmth:" + device.entityId)
            }
        }
        let kelvin = ColorTemperatureRange(state: store[device.entityId]).kelvin(at: fraction)
        guard let call = ServiceCall.setColorTemperature(device, kelvin: kelvin) else { return }
        await perform(call, revertEntity: nil)
    }

    private func perform(_ call: ServiceCall, revertEntity: String?) async {
        guard let client else { return }
        do {
            _ = try await client.send(call.commandPayload)
        } catch {
            log.error("\(call.domain, privacy: .public).\(call.service, privacy: .public) failed: \(String(describing: error), privacy: .public) on \(call.entityId, privacy: .private)")
            // Optimistic UI: put the row back the way HA still has it.
            if let revertEntity { onEntitiesChanged?([revertEntity]) }
        }
    }

    // MARK: - Connection

    /// Opens a socket on one route and signs in on it. Throws when the route
    /// does not answer in time, so the caller can try the next one.
    private func open(_ route: ServerRoute, token: String) async throws -> HAClient {
        let client = HAClient(transport: URLSessionTransport(), handshakeTimeout: route.handshakeTimeout)
        self.client = client
        // Wired before the handshake: the socket can die the moment the reader
        // starts, and a drop nobody hears never reconnects.
        await client.setOnClose { [weak self] reason in
            Task { @MainActor in
                guard let self, self.client === client else { return }
                self.handleDrop(reason: reason)
            }
        }
        do {
            try await client.connect(url: route.websocket, token: token)
            return client
        } catch {
            // A failed route must not answer for the next one's drops.
            if self.client === client { self.client = nil }
            throw error
        }
    }

    private func connected(_ client: HAClient, via route: ServerRoute) {
        reconnectAttempt = 0
        log.notice("connected via \(route.isHomeNetwork ? "home network" : "server address", privacy: .public)")
        update {
            $0.connection = .connected
            $0.route = route
        }
        Task {
            do {
                await loadHouseConfig()
                await loadWeather()
                try await loadDashboards()
                await loadScriptFields()
                await watchScriptServices()
                await watchAutomationReloads()
            } catch {
                // A reload replaced this client meanwhile; the new one owns
                // the connection state.
                guard self.client === client else { return }
                handleDrop(reason: error.localizedDescription)
            }
        }
    }

    /// A climate entity carries no unit of its own — the house has one. Its
    /// location and time zone are what automation times are worked out in.
    private func loadHouseConfig() async {
        guard let client,
              let config = try? await client.send(["type": .string("get_config")])
        else { return }
        let location = config["latitude"]?.double.flatMap { latitude in
            config["longitude"]?.double.map { SunLocation(latitude: latitude, longitude: $0) }
        }
        let zone = config["time_zone"]?.string.flatMap(TimeZone.init(identifier:))
        update {
            if let unit = config["unit_system"]?["temperature"]?.string { $0.temperatureUnit = unit }
            $0.sunLocation = location
            $0.houseTimeZone = zone
        }
    }

    // MARK: - Automation times

    /// Reads the triggers of every automation the dashboard shows, one
    /// `automation/config` each, so their rows can say when they run next.
    private func loadAutomationTriggers() async {
        guard let client else { return }
        let generation = loadGeneration
        let ids = Set(refs.map(\.entityId).filter { $0.hasPrefix("automation.") }).sorted()
        var triggers: [String: [ScheduleTrigger]] = [:]
        for id in ids {
            do {
                let reply = try await client.send(["type": .string("automation/config"),
                                                   "entity_id": .string(id)])
                triggers[id] = reply["config"].map(AutomationSchedule.triggers(fromConfig:)) ?? []
            } catch {
                log.info("automation/config failed for \(id, privacy: .private): \(String(describing: error), privacy: .public)")
            }
        }
        guard self.client === client, generation == loadGeneration,
              triggers != snapshot.automationTriggers else { return }
        update { $0.automationTriggers = triggers }
    }

    /// Editing an automation in Home Assistant reloads them all; read the
    /// triggers again so a changed time shows without a reconnect.
    private func watchAutomationReloads() async {
        guard let client else { return }
        do {
            try await client.subscribe([
                "type": .string("subscribe_events"),
                "event_type": .string("automation_reloaded"),
            ], onEvent: { [weak self] _ in
                Task { @MainActor in self?.scheduleAutomationReload() }
            })
        } catch {
            log.info("automation_reloaded subscription failed: \(String(describing: error), privacy: .public)")
        }
    }

    private func scheduleAutomationReload() {
        automationReload?.cancel()
        automationReload = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.loadAutomationTriggers()
        }
    }

    // MARK: - Script fields

    /// Which scripts take input, from `get_services` — every service in the
    /// house, so it is read on connect, on a dashboard switch, and when a
    /// script is re-registered, not on every state change.
    private func loadScriptFields() async {
        guard let client else { return }
        do {
            let frame = try await client.sendForFrameText(["type": .string("get_services")])
            guard self.client === client else { return }
            let fields = ScriptFields.parse(servicesFrame: frame)
            log.info("scripts with fields: \(fields.count, privacy: .public)")
            guard fields != snapshot.scriptFields else { return }
            update { $0.scriptFields = fields }
        } catch {
            log.error("get_services failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// Reloading scripts re-registers their services, so a field added in
    /// Home Assistant reaches the menu without a reconnect.
    private func watchScriptServices() async {
        guard let client else { return }
        for type in ["service_registered", "service_removed"] {
            do {
                try await client.subscribe([
                    "type": .string("subscribe_events"),
                    "event_type": .string(type),
                ], onEvent: { [weak self] event in
                    guard event["data"]?["domain"]?.string == "script" else { return }
                    Task { @MainActor in self?.scheduleScriptFieldsReload() }
                })
            } catch {
                log.info("\(type, privacy: .public) subscription failed: \(String(describing: error), privacy: .public)")
            }
        }
    }

    private func scheduleScriptFieldsReload() {
        scriptFieldsReload?.cancel()
        scriptFieldsReload = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.loadScriptFields()
        }
    }

    // MARK: - Weather

    /// Lists the weather entities from the entity registry's display list —
    /// small, where `get_states` is every entity in the house in one message —
    /// and subscribes to them and the sun. All of them, not just the chosen
    /// one: Preferences ▸ Weather shows their names, and switching is instant.
    private func loadWeather() async {
        guard let client else { return }
        let listing = try? await client.send(["type": .string("config/entity_registry/list_for_display")])
        weatherIds = (listing?["entities"]?.array ?? [])
            .compactMap { $0["ei"]?.string }
            .filter { $0.hasPrefix("weather.") }
            .sorted()
        guard !weatherIds.isEmpty else { return }
        do {
            skySubscriptionId = try await client.subscribe([
                "type": .string("subscribe_entities"),
                "entity_ids": .array((weatherIds + ["sun.sun"]).map { .string($0) }),
            ], onEvent: { [weak self] event in
                Task { @MainActor in self?.applySkyEvent(event) }
            })
        } catch {
            log.error("weather subscription failed: \(String(describing: error), privacy: .public)")
        }
    }

    private func applySkyEvent(_ event: JSONValue) {
        guard !skyStore.apply(event).isEmpty else { return }
        updateWeather()
    }

    /// Follow a different weather entity; nil picks one, "" turns it off.
    func setWeatherEntity(_ entityId: String?) {
        settings.weatherEntity = entityId
        updateWeather()
    }

    private func updateWeather() {
        let chosen: String?
        switch settings.weatherEntity {
        case nil: chosen = WeatherReport.automaticEntity(from: weatherIds)
        case ""?: chosen = nil
        case let id?: chosen = weatherIds.contains(id) ? id : WeatherReport.automaticEntity(from: weatherIds)
        }
        followForecast(of: chosen)
        let report = chosen.flatMap {
            WeatherReport(weather: skyStore[$0], sun: skyStore["sun.sun"], unit: snapshot.temperatureUnit,
                          hourly: hourly)
        }
        let entities = weatherIds.map { ($0, skyStore[$0]?.friendlyName ?? $0) }
        snapshot.weatherEntities = entities
        snapshot.weatherEntity = chosen
        snapshot.weather = report
        onWeatherChange?()
    }

    /// Subscribes to the followed entity's hourly forecast, dropping the last
    /// one's. A provider without an hourly forecast refuses, and the icon falls
    /// back to the entity's own attributes.
    private func followForecast(of entity: String?) {
        guard entity != forecastEntity, let client else { return }
        let previous = forecastSubscriptionId
        forecastEntity = entity
        forecastSubscriptionId = nil
        hourly = nil
        Task { [weak self] in
            if let previous { await client.unsubscribe(previous) }
            guard let entity else { return }
            do {
                let id = try await client.subscribe([
                    "type": .string("weather/subscribe_forecast"),
                    "entity_id": .string(entity),
                    "forecast_type": .string("hourly"),
                ], onEvent: { [weak self] event in
                    Task { @MainActor in self?.applyForecast(event, for: entity) }
                })
                guard let self, self.client === client, self.forecastEntity == entity else {
                    await client.unsubscribe(id)
                    return
                }
                self.forecastSubscriptionId = id
            } catch {
                self?.log.info("no hourly forecast: \(String(describing: error), privacy: .public)")
            }
        }
    }

    private func applyForecast(_ event: JSONValue, for entity: String) {
        guard entity == forecastEntity else { return }
        hourly = event["forecast"]?.array
        updateWeather()
    }

    private func loadDashboards() async throws {
        guard let client else { return }
        let result = try await client.send(["type": .string("lovelace/dashboards/list")])
        let all = DashboardListing.list(from: result)
        allDashboards = all
        // Dashboard titles and entity ids name someone's home. They stay
        // private in the log (visible with `log --info` on this machine, not
        // baked into sysdiagnose bundles); only counts are public.
        log.info("dashboards: \(all.count, privacy: .public) — \(all.map(\.title).joined(separator: ", "), privacy: .private)")
        var listings = settings.visible(from: all)
        guard var chosen = settings.defaultDashboard(from: listings) else { return }

        // A dashboard whose config cannot be read is not pickable; drop it and
        // fall through to the next candidate.
        while true {
            do {
                try await loadDashboard(chosen)
                break
            } catch {
                log.info("dropping unreadable dashboard \(chosen.title, privacy: .private)")
                listings.removeAll { $0.urlPath == chosen.urlPath }
                update { $0.dashboards = listings }
                guard let next = listings.first else { return }
                chosen = next
            }
        }
        log.info("selected dashboard: \(chosen.title, privacy: .private)")
        update {
            $0.dashboards = listings
            $0.selected = chosen
        }
    }

    /// Picker changes have nowhere to report a failure, so they log it instead.
    private func loadDashboardLoggingErrors(_ dashboard: DashboardListing) async {
        do {
            try await loadDashboard(dashboard)
        } catch {
            log.error("dashboard \(dashboard.title, privacy: .private) failed to load")
        }
    }

    /// Bumped by every dashboard load. A load that finds a newer one started
    /// while it awaited Home Assistant stops, so a slow reply for a dashboard
    /// you've already switched away from can't replace the newer one's rows
    /// (the picker would say one dashboard while showing another's devices).
    private var loadGeneration = 0

    private func loadDashboard(_ dashboard: DashboardListing) async throws {
        guard let client else { return }
        loadGeneration += 1
        let generation = loadGeneration
        var payload: [String: JSONValue] = ["type": .string("lovelace/config")]
        if let urlPath = dashboard.urlPath { payload["url_path"] = .string(urlPath) }

        let config = try await client.send(payload)
        guard generation == loadGeneration else { return }
        refs = DashboardParser.references(in: config)
        awaitingFirstSnapshot = true

        if let existing = subscriptionId {
            await client.unsubscribe(existing)
            subscriptionId = nil
        }
        store.reset()

        // Card visibility conditions can read entities the dashboard does not
        // show; their state is needed to decide what it does.
        var ids = refs.map(\.entityId)
        let shown = Set(ids)
        ids += refs.reduce(into: Set<String>()) { $0.formUnion($1.conditionEntityIds) }.subtracting(shown).sorted()
        guard !ids.isEmpty else {
            update { $0.groups = [] }
            return
        }
        let subscription = try await client.subscribe([
            "type": .string("subscribe_entities"),
            "entity_ids": .array(ids.map { .string($0) }),
        ], onEvent: { [weak self] event in
            Task { @MainActor in
                // Events from a superseded dashboard's subscription are dropped.
                guard let self, generation == self.loadGeneration else { return }
                self.applyEvent(event)
            }
        })
        guard generation == loadGeneration else {
            await client.unsubscribe(subscription)
            return
        }
        subscriptionId = subscription
        await loadAutomationTriggers()
    }

    private func applyEvent(_ event: JSONValue) {
        let changed = store.apply(event)
        guard !changed.isEmpty else { return }
        snapshot.states = store.states

        // A kind can change with state (a cover only reports SET_POSITION once
        // it is known), and names arrive with the first snapshot, so the first
        // event after a load rebuilds rather than patches.
        if awaitingFirstSnapshot || snapshot.groups.isEmpty {
            awaitingFirstSnapshot = false
            rebuildGroups()
        } else {
            onEntitiesChanged?(changed)
        }
    }

    private func rebuildGroups() {
        snapshot.states = store.states
        snapshot.groups = DeviceCatalog.build(refs: refs, states: store.states, showSensors: settings.showSensors)
        // A gauge or padlock in a heading is shown too, just not as a row.
        let shown = snapshot.groups.flatMap { $0.devices + [$0.headingLock, $0.headingGauge].compactMap { $0 } }
        let shownIds = Set(shown.map(\.entityId))
        let skipped = refs.map(\.entityId).filter { !shownIds.contains($0) }
        let rowSummary = shown.map { "\($0.entityId)=\($0.kind)" }.joined(separator: ", ")
        log.info("rows: \(shown.count, privacy: .public) shown, \(skipped.count, privacy: .public) skipped — \(rowSummary, privacy: .private) | \(skipped.joined(separator: ", "), privacy: .private)")
        onSnapshotChange?(snapshot)
    }

    private func handleDrop(reason: String) {
        // Notice, not info: info is not kept, and a drop is what to look for
        // when the menu stopped answering.
        log.notice("connection dropped: \(reason, privacy: .public)")
        client = nil
        subscriptionId = nil
        update { $0.connection = .unreachable(reason) }
        scheduleReconnect()
    }

    private func scheduleReconnect() {
        guard reconnectTask == nil else { return }
        let delay = ReconnectPolicy.delay(attempt: reconnectAttempt)
        reconnectAttempt += 1
        log.info("reconnecting in \(delay, privacy: .public)s")
        let attempt = reconnectAttempt
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.reconnectTask = nil
            // reloadConfiguration resets the counter, so carry it across a
            // genuine retry: otherwise every failure waits only one second.
            self.reloadConfiguration()
            self.reconnectAttempt = attempt
        }
    }

    /// Mullvad connecting or disconnecting kills or restores the Tailscale
    /// route to HA (a dead socket's reconnect then finds the home-network one).
    /// Waiting out the backoff after a network change wastes up to thirty
    /// seconds when the server is already reachable again.
    private func startPathMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            Task { @MainActor in
                guard let self else { return }
                switch self.snapshot.connection {
                case .unreachable: self.retryNow()
                // The route the socket used may be gone, and a dead socket
                // need not say so: ask Home Assistant.
                case .connected: self.checkLiveness()
                default: break
                }
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.nicholaspsmith.Homestead.path"))
        pathMonitor = monitor
    }

    /// After sleep the server may have closed the socket long ago without the
    /// Mac hearing it.
    private func watchForWake() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                switch self.snapshot.connection {
                case .connected: self.checkLiveness()
                case .unreachable: self.retryNow()
                default: break
                }
            }
        }
    }

    /// A ping with a short fuse; no pong closes the connection, and the drop
    /// reconnects.
    private func checkLiveness() {
        guard livenessCheck == nil, let client else { return }
        livenessCheck = Task { [weak self] in
            await client.checkAlive(timeout: 5)
            self?.livenessCheck = nil
        }
    }

    private func update(_ change: (inout Snapshot) -> Void) {
        change(&snapshot)
        onSnapshotChange?(snapshot)
    }
}
