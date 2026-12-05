import XCTest
@testable import RackplanerKit

final class RackTests: XCTestCase {
    private let oneU = DeviceSpec(id: "t.1u", manufacturer: "Test", model: "1HE", category: .audio, heightUnits: 1, depthMM: 300)
    private let twoU = DeviceSpec(id: "t.2u", manufacturer: "Test", model: "2HE", category: .audio, heightUnits: 2, depthMM: 300)

    func testCannotPlaceOutsideRack() {
        let rack = Rack(name: "R", heightUnits: 4)
        XCTAssertFalse(rack.canPlace(twoU, at: 4, side: .front))
        XCTAssertFalse(rack.canPlace(oneU, at: 0, side: .front))
        XCTAssertTrue(rack.canPlace(twoU, at: 3, side: .front))
    }

    func testSameSideOverlapIsRejected() {
        var rack = Rack(name: "R", heightUnits: 4)
        rack.devices.append(MountedDevice(spec: twoU, position: 2))
        XCTAssertFalse(rack.canPlace(oneU, at: 3, side: .front))
        XCTAssertTrue(rack.canPlace(oneU, at: 4, side: .front))
    }

    func testOppositeSideNeedsEnoughDepth() {
        var rack = Rack(name: "R", heightUnits: 4)
        rack.devices.append(MountedDevice(spec: oneU, position: 1, side: .front))
        XCTAssertFalse(rack.canPlace(oneU, at: 1, side: .rear), "Ohne Rack-Tiefe keine Überlappung")
        rack.depthMM = 600
        XCTAssertTrue(rack.canPlace(oneU, at: 1, side: .rear))
        rack.depthMM = 500
        XCTAssertFalse(rack.canPlace(oneU, at: 1, side: .rear))
    }

    func testFirstFreePositionStartsAtTop() {
        var rack = Rack(name: "R", heightUnits: 4)
        XCTAssertEqual(rack.firstFreePosition(for: twoU, side: .front), 3)
        rack.devices.append(MountedDevice(spec: twoU, position: 3))
        XCTAssertEqual(rack.firstFreePosition(for: twoU, side: .front), 1)
        rack.devices.append(MountedDevice(spec: twoU, position: 1))
        XCTAssertNil(rack.firstFreePosition(for: oneU, side: .front))
    }
}
