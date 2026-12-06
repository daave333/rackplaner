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

    func testPrototypeManufacturersArePresent() throws {
        let library = try DeviceLibrary.loadBundled()
        for manufacturer in ["Sennheiser", "Shure", "Allen & Heath"] {
            XCTAssertGreaterThanOrEqual(library.search("", manufacturer: manufacturer).count, 15, manufacturer)
        }
        XCTAssertFalse(library.search("dlive dm48").isEmpty)
        XCTAssertFalse(library.search("allen heath").isEmpty, "Suche ohne & findet Allen & Heath")
    }

    /// Geprüfte Geräte müssen Quelle, Tiefe und Gewicht haben, ungeprüfte einen Hinweis oder eine Quelle.
    func testVerifiedDevicesHaveSourceAndData() throws {
        let library = try DeviceLibrary.loadBundled()
        for device in library.devices where device.manufacturer != "Generisch" {
            if device.verified {
                XCTAssertNotNil(device.source, "\(device.id): Quelle fehlt")
                XCTAssertNotNil(device.depthMM, "\(device.id): Tiefe fehlt")
                XCTAssertNotNil(device.weightKG, "\(device.id): Gewicht fehlt")
            }
            if let weight = device.weightKG { XCTAssertLessThan(weight, 100, device.id) }
            if let source = device.source { XCTAssertTrue(source.hasPrefix("https://"), device.id) }
        }
    }
}
