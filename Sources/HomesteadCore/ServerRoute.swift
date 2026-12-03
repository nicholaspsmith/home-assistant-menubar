// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith

import Foundation

/// One way to reach Home Assistant, and how long to give it.
///
/// The server address is the one signed in with — often a Tailscale address,
/// so it works away from home. But a VPN such as Mullvad blocks apps from
/// Tailscale's addresses while it is connected, and lets the LAN through. So an
/// optional home-network address is tried first, on a short fuse: at home it
/// answers in milliseconds, and away from home it costs only a few seconds
/// before the server address gets its turn. Both are the same Home Assistant,
/// so the same tokens work on either.
public struct ServerRoute: Equatable, Sendable {
    /// The http(s) root: where tokens are refreshed.
    public let base: URL
    public let websocket: URL
    public let isHomeNetwork: Bool
    /// How long the WebSocket handshake (and a token refresh) may take.
    public let handshakeTimeout: TimeInterval

    public static let homeNetworkTimeout: TimeInterval = 4
    public static let serverTimeout: TimeInterval = 15

    /// The routes to try, in order: the home-network address, if there is one
    /// and it differs from the server address, then the server address. Empty
    /// when the server address is missing or unusable — the app is then
    /// unconfigured, since signing in needs it.
    public static func candidates(server: String?, homeNetwork: String?) -> [ServerRoute] {
        guard let server, let serverRoute = route(from: server, isHomeNetwork: false) else { return [] }
        guard let homeNetwork, let homeRoute = route(from: homeNetwork, isHomeNetwork: true),
              homeRoute.base != serverRoute.base
        else { return [serverRoute] }
        return [homeRoute, serverRoute]
    }

    private static func route(from text: String, isHomeNetwork: Bool) -> ServerRoute? {
        guard let base = HAAuth.baseURL(from: text), let websocket = HAURL.websocketURL(from: text) else {
            return nil
        }
        return ServerRoute(base: base, websocket: websocket, isHomeNetwork: isHomeNetwork,
                           handshakeTimeout: isHomeNetwork ? homeNetworkTimeout : serverTimeout)
    }
}
