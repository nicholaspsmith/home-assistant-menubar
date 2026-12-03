// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith

import XCTest
@testable import HomesteadCore

final class ServerRouteTests: XCTestCase {
    func testServerAloneIsTheOnlyRoute() {
        let routes = ServerRoute.candidates(server: "http://100.67.77.128:8123", homeNetwork: nil)
        XCTAssertEqual(routes.map(\.base.absoluteString), ["http://100.67.77.128:8123"])
        XCTAssertEqual(routes.first?.websocket.absoluteString, "ws://100.67.77.128:8123/api/websocket")
        XCTAssertEqual(routes.first?.isHomeNetwork, false)
        XCTAssertEqual(routes.first?.handshakeTimeout, ServerRoute.serverTimeout)
    }

    func testHomeNetworkIsTriedFirstWithAShortDeadline() {
        let routes = ServerRoute.candidates(server: "http://100.67.77.128:8123",
                                            homeNetwork: "http://192.168.1.209:8123")
        XCTAssertEqual(routes.map(\.base.absoluteString),
                       ["http://192.168.1.209:8123", "http://100.67.77.128:8123"])
        XCTAssertEqual(routes.map(\.isHomeNetwork), [true, false])
        XCTAssertEqual(routes.first?.handshakeTimeout, ServerRoute.homeNetworkTimeout)
        XCTAssertLessThan(ServerRoute.homeNetworkTimeout, ServerRoute.serverTimeout)
    }

    func testABareHomeAddressGetsHTTP() {
        let routes = ServerRoute.candidates(server: "http://100.67.77.128:8123", homeNetwork: "192.168.1.209:8123")
        XCTAssertEqual(routes.first?.base.absoluteString, "http://192.168.1.209:8123")
    }

    func testTheSameAddressTwiceIsTriedOnce() {
        let routes = ServerRoute.candidates(server: "http://ha.local:8123/", homeNetwork: "ha.local:8123")
        XCTAssertEqual(routes.count, 1)
        // One address is the server address: it keeps the long deadline.
        XCTAssertEqual(routes.first?.isHomeNetwork, false)
    }

    func testAnUnusableHomeAddressIsIgnored() {
        let routes = ServerRoute.candidates(server: "http://100.67.77.128:8123", homeNetwork: "http://")
        XCTAssertEqual(routes.map(\.base.absoluteString), ["http://100.67.77.128:8123"])
    }

    func testNoServerMeansNoRoutesEvenWithAHomeAddress() {
        // Signing in happens against the server address; without one the app
        // is unconfigured, whatever else is filled in.
        XCTAssertTrue(ServerRoute.candidates(server: nil, homeNetwork: "http://192.168.1.209:8123").isEmpty)
        XCTAssertTrue(ServerRoute.candidates(server: "http://", homeNetwork: nil).isEmpty)
    }

    func testHTTPSHomeAddressBecomesWSS() {
        let routes = ServerRoute.candidates(server: "https://ha.example.com", homeNetwork: "https://ha.lan")
        XCTAssertEqual(routes.first?.websocket.absoluteString, "wss://ha.lan/api/websocket")
    }
}
