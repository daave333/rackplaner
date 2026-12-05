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
}
