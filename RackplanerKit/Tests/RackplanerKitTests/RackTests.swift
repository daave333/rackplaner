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

    private let half = DeviceSpec(id: "t.half", manufacturer: "Test", model: "Halb", category: .audio, heightUnits: 1, width: .half, depthMM: 200, weightKG: 1, powerW: 10, verified: true)

    func testHalfWidthDevicesSitSideBySide() {
        var rack = Rack(name: "R", heightUnits: 2)
        XCTAssertNotNil(rack.insert(half, at: 2, side: .front, slot: 0))
        XCTAssertTrue(rack.canPlace(half, at: 2, side: .front, slot: 1))
        XCTAssertFalse(rack.canPlace(half, at: 2, side: .front, slot: 0))
        XCTAssertFalse(rack.canPlace(half, at: 2, side: .front, slot: 2), "Nur zwei Plätze bei halber Breite")
        XCTAssertFalse(rack.canPlace(oneU, at: 2, side: .front), "Volle Breite überschneidet das halbe Gerät")
        XCTAssertEqual(rack.firstFreeSpot(for: half, side: .front)?.position, 2)
        XCTAssertEqual(rack.firstFreeSpot(for: half, side: .front)?.slot, 1)
        rack.insertAtFirstFreeSpot(half, side: .front)
        XCTAssertEqual(rack.usedUnits(on: .front), 1, "Zwei halbe Geräte belegen zusammen eine HE")
    }

    func testMoveAndRemove() {
        var rack = Rack(name: "R", heightUnits: 4)
        let a = rack.insert(twoU, at: 1, side: .front)!
        let b = rack.insert(oneU, at: 4, side: .front)!
        XCTAssertFalse(rack.move(b.id, to: 2, side: .front), "Ziel ist belegt")
        XCTAssertTrue(rack.move(b.id, to: 3, side: .front))
        XCTAssertTrue(rack.move(a.id, to: 1, side: .front), "Ein Gerät überschneidet sich nicht mit sich selbst")
        XCTAssertEqual(rack.device(withID: b.id)?.position, 3)
        XCTAssertEqual(rack.remove(a.id)?.id, a.id)
        XCTAssertEqual(rack.devices.map(\.id), [b.id])
        XCTAssertNil(rack.remove(a.id))
    }

    func testAdoptKeepsID() {
        var source = Rack(name: "A", heightUnits: 2)
        var target = Rack(name: "B", heightUnits: 2)
        let device = source.insert(oneU, at: 1, side: .front)!
        let removed = source.remove(device.id)!
        XCTAssertTrue(target.adopt(removed, at: 2, side: .rear))
        XCTAssertEqual(target.device(withID: device.id)?.side, .rear)
        XCTAssertTrue(source.devices.isEmpty)
    }

    func testWeightIncludesCase() {
        var rack = Rack(name: "R", heightUnits: 4, caseWeightKG: 12.5)
        rack.insert(half, at: 1, side: .front)
        XCTAssertEqual(rack.devicesWeightKG, 1)
        XCTAssertEqual(rack.totalWeightKG, 13.5)
        XCTAssertEqual(rack.totalPowerW, 10)
    }

    func testWarnings() {
        var rack = Rack(name: "R", heightUnits: 4, depthMM: 250, maxLoadKG: 0.5)
        rack.insert(half, at: 1, side: .front)
        XCTAssertTrue(rack.warnings.contains { $0.kind == .overLoad })
        XCTAssertFalse(rack.warnings.contains { $0.kind == .tooDeep }, "200 mm passen in 250 mm")
        rack.insert(oneU, at: 4, side: .front)
        XCTAssertTrue(rack.warnings.contains { $0.kind == .tooDeep })
        XCTAssertTrue(rack.warnings.contains { $0.kind == .unverified })
        XCTAssertTrue(rack.warnings.contains { $0.kind == .missingData })
        XCTAssertEqual(rack.warnings.first?.severity, .error)

        rack.heightUnits = 3
        XCTAssertTrue(rack.warnings.contains { $0.kind == .outsideRack })
    }

    func testOverlapWarningAfterDepthChange() {
        var rack = Rack(name: "R", heightUnits: 2, depthMM: 600)
        rack.insert(oneU, at: 1, side: .front)
        XCTAssertNotNil(rack.insert(oneU, at: 1, side: .rear))
        XCTAssertFalse(rack.warnings.contains { $0.kind == .overlapping })
        rack.depthMM = 500
        XCTAssertEqual(rack.warnings.filter { $0.kind == .overlapping }.count, 1)
    }

    func testPowerWarning() {
        let amp = DeviceSpec(id: "t.amp", manufacturer: "Test", model: "Amp", category: .audio, heightUnits: 2, weightKG: 10, powerW: 2000, verified: true)
        var rack = Rack(name: "R", heightUnits: 4)
        rack.insert(amp, at: 1, side: .front)
        XCTAssertFalse(rack.warnings.contains { $0.kind == .overPower })
        rack.insert(amp, at: 3, side: .front)
        XCTAssertTrue(rack.warnings.contains { $0.kind == .overPower })
    }
}
