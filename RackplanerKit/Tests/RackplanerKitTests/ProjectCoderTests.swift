import XCTest
@testable import RackplanerKit

final class ProjectCoderTests: XCTestCase {
    func testRoundTrip() throws {
        var project = Project.newProject()
        let spec = DeviceSpec(id: "t.1u", manufacturer: "Test", model: "1HE", category: .audio, heightUnits: 1,
                              rearConnectors: [Connector(type: "XLR", count: 2)])
        project.racks[0].devices.append(MountedDevice(spec: spec, position: 5, side: .rear, label: "Funk 1"))
        let data = try ProjectCoder.encode(project)
        XCTAssertEqual(try ProjectCoder.decode(data), project)
    }

    func testNewerFormatIsRejected() throws {
        let json = #"{"formatVersion": 999, "info": {"name": "X"}, "racks": []}"#
        XCTAssertThrowsError(try ProjectCoder.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ProjectCoderError, .newerFormat(found: 999, supported: Project.currentFormatVersion))
        }
    }

    func testOptionalDeviceFieldsHaveDefaults() throws {
        let json = #"{"id":"x","manufacturer":"M","model":"A","category":"light","heightUnits":2}"#
        let spec = try JSONDecoder().decode(DeviceSpec.self, from: Data(json.utf8))
        XCTAssertEqual(spec.width, .full)
        XCTAssertEqual(spec.rearConnectors, [])
        XCTAssertFalse(spec.verified)
    }

    func testOlderFilesWithoutNewFieldsStillOpen() throws {
        let id = UUID().uuidString
        let json = """
        {"formatVersion": 1, "info": {"name": "Alt"}, "racks": [{"id": "\(id)", "name": "R", "heightUnits": 4, "kind": "flightcase",
          "devices": [{"id": "\(UUID().uuidString)", "position": 1, "side": "front",
            "spec": {"id": "x", "manufacturer": "M", "model": "A", "category": "audio", "heightUnits": 1}}]}]}
        """
        let project = try ProjectCoder.decode(Data(json.utf8))
        XCTAssertEqual(project.racks[0].devices[0].slot, 0)
        XCTAssertNil(project.racks[0].caseWeightKG)
        XCTAssertNil(project.racks[0].devices[0].spec.source)
    }

    func testNewFieldsRoundTrip() throws {
        var project = Project.newProject()
        project.racks[0].caseWeightKG = 18
        project.racks[0].maxLoadKG = 80
        let spec = DeviceSpec(id: "t.half", manufacturer: "Test", model: "Halb", category: .audio, heightUnits: 1, width: .half,
                              verified: true, source: "https://example.com/datenblatt.pdf", notes: "geprüft")
        project.racks[0].insert(spec, at: 1, side: .front, slot: 1)
        let decoded = try ProjectCoder.decode(try ProjectCoder.encode(project))
        XCTAssertEqual(decoded, project)
        XCTAssertEqual(decoded.racks[0].devices[0].slot, 1)
    }
}
