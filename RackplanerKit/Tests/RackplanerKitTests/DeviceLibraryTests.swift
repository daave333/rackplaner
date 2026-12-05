import XCTest
@testable import RackplanerKit

final class DeviceLibraryTests: XCTestCase {
    func testBundledLibraryLoadsAndIsValid() throws {
        let library = try DeviceLibrary.loadBundled()
        XCTAssertFalse(library.devices.isEmpty)
        XCTAssertEqual(Set(library.devices.map(\.id)).count, library.devices.count, "IDs müssen eindeutig sein")
        for device in library.devices {
            XCTAssertGreaterThan(device.heightUnits, 0, device.id)
            XCTAssertFalse(device.model.isEmpty, device.id)
        }
    }

    func testSearchMatchesAllTokensIgnoringCaseAndUmlauts() throws {
        let library = try DeviceLibrary.loadBundled()
        XCTAssertEqual(library.search("shure ulxd4q").map(\.id), ["shure.ulxd4q"])
        XCTAssertTrue(library.search("LUFTUNG").contains { $0.id == "generic.vent-1u" })
        XCTAssertEqual(library.search("").count, library.devices.count)
    }

    func testSearchFiltersByCategoryAndManufacturer() throws {
        let library = try DeviceLibrary.loadBundled()
        XCTAssertTrue(library.search("", category: .video).allSatisfy { $0.category == .video })
        XCTAssertTrue(library.search("", manufacturer: "Yamaha").allSatisfy { $0.manufacturer == "Yamaha" })
    }
}
