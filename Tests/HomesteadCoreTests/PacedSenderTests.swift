// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith
import XCTest
@testable import HomesteadCore

@MainActor
final class PacedSenderTests: XCTestCase {
    /// Pauses last until the test ends them, so no test depends on timing.
    @MainActor
    private final class Pauses {
        private var waiting: [CheckedContinuation<Void, Never>] = []
        func pause(_: TimeInterval) async { await withCheckedContinuation { waiting.append($0) } }
        func end() async {
            let ended = waiting
            waiting = []
            ended.forEach { $0.resume() }
            await PacedSenderTests.settle()
        }
    }

    fileprivate static func settle() async { for _ in 0..<50 { await Task.yield() } }

    private let pauses = Pauses()
    private var sent: [String] = []
    private lazy var sender = PacedSender(interval: 0.33) { [pauses] in await pauses.pause($0) }

    private func submit(_ value: String, key: String = "lamp") {
        sender.submit(key) { [weak self] in self?.sent.append(value) }
    }

    func testFirstChangeGoesOutAtOnce() async {
        submit("10%")
        await Self.settle()
        XCTAssertEqual(sent, ["10%"])
    }

    func testChangesDuringThePauseWaitAndOnlyTheLastIsSent() async {
        submit("10%")
        await Self.settle()
        for value in ["20%", "30%", "40%"] {
            submit(value)
            await Self.settle()
        }
        XCTAssertEqual(sent, ["10%"])
        await pauses.end()
        XCTAssertEqual(sent, ["10%", "40%"])
    }

    func testAChangeAfterAQuietPauseGoesOutAtOnce() async {
        submit("10%")
        await Self.settle()
        await pauses.end()
        submit("20%")
        await Self.settle()
        XCTAssertEqual(sent, ["10%", "20%"])
    }

    func testDevicesDoNotHoldEachOtherUp() async {
        submit("left", key: "left")
        submit("right", key: "right")
        await Self.settle()
        XCTAssertEqual(sent.sorted(), ["left", "right"])
    }

    /// Switching a lamp off mid-drag must not be undone by a late brightness.
    func testADroppedChangeIsNeverSent() async {
        submit("10%")
        await Self.settle()
        submit("20%")
        sender.dropWaiting("lamp")
        await pauses.end()
        XCTAssertEqual(sent, ["10%"])
    }

    /// The real clock: a drag reporting far faster than the interval.
    func testADragIsHeldToTheInterval() async {
        let sender = PacedSender(interval: 0.1)
        var values: [Int] = []
        let start = Date()
        for value in 1...50 {
            sender.submit("lamp") { values.append(value) }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertLessThanOrEqual(values.count, Int(Date().timeIntervalSince(start) / 0.1) + 1)
        XCTAssertEqual(values.last, 50)
    }
}
