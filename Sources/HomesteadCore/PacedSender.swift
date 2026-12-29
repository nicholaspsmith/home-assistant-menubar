// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith

import Foundation

/// Holds a slider drag to a pace the device can follow: the first change goes
/// out at once, then at most one per `interval` for each key, always the
/// newest, so the drag's final position is never lost.
///
/// Waiting for Home Assistant's reply is not enough on its own. It answers
/// before a Wi-Fi bulb has acted, so drags reached bulbs at up to 30 state
/// changes a second, and two of them stopped answering.
@MainActor
public final class PacedSender {
    public typealias Send = @MainActor () async -> Void

    private let interval: TimeInterval
    private let pause: @MainActor (TimeInterval) async -> Void
    /// Keys with a send in flight or still inside its pause.
    private var busy: Set<String> = []
    private var waiting: [String: Send] = [:]

    public init(interval: TimeInterval,
                pause: @escaping @MainActor (TimeInterval) async -> Void = {
                    try? await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000))
                }) {
        self.interval = interval
        self.pause = pause
    }

    /// Sends now, or replaces whatever is waiting for this key's next turn.
    public func submit(_ key: String, _ send: @escaping Send) {
        waiting[key] = send
        guard busy.insert(key).inserted else { return }
        Task {
            while let next = waiting.removeValue(forKey: key) {
                await next()
                await pause(interval)
            }
            busy.remove(key)
        }
    }

    /// Forgets a change that has not gone out yet.
    public func dropWaiting(_ key: String) {
        waiting[key] = nil
    }
}
