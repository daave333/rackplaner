import SwiftUI
import RackplanerKit

@main
struct RackplanerApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: RackplanDocument()) { file in
            ProjectView(document: file.$document)
        }
    }
}

/// Die mitgelieferte Gerätebibliothek, einmal beim Start geladen.
enum AppLibrary {
    static let shared: DeviceLibrary = {
        do {
            return try DeviceLibrary.loadBundled()
        } catch {
            assertionFailure("Bibliothek konnte nicht geladen werden: \(error)")
            return DeviceLibrary(devices: [])
        }
    }()
}
