import Foundation

/// Inhalt einer Bibliotheksdatei, z. B. Library/shure.json.
public struct LibraryFile: Codable, Sendable {
    public var formatVersion: Int
    public var manufacturer: String
    public var devices: [DeviceSpec]
}

public enum DeviceLibraryError: Error, LocalizedError {
    case bundledLibraryMissing
    case duplicateID(String)

    public var errorDescription: String? {
        switch self {
        case .bundledLibraryMissing: return "Die mitgelieferte Gerätebibliothek wurde nicht gefunden."
        case let .duplicateID(id): return "Die Geräte-ID \(id) kommt in der Bibliothek mehrfach vor."
        }
    }
}

/// Die Gerätebibliothek. Wird komplett in den Speicher geladen und dort
/// durchsucht; bei einigen tausend Geräten ist das schnell genug.
public struct DeviceLibrary: Sendable {
    public private(set) var devices: [DeviceSpec]
    private var searchKeys: [String]

    public init(devices: [DeviceSpec]) {
        let sorted = devices.sorted {
            $0.manufacturer == $1.manufacturer ? $0.model < $1.model : $0.manufacturer < $1.manufacturer
        }
        self.devices = sorted
        self.searchKeys = sorted.map {
            DeviceLibrary.normalize("\($0.manufacturer) \($0.model) \($0.category.displayName) \($0.id)")
        }
    }

    /// Lädt die mit der App mitgelieferte Bibliothek.
    public static func loadBundled() throws -> DeviceLibrary {
        guard let url = Bundle.module.url(forResource: "Library", withExtension: nil) else {
            throw DeviceLibraryError.bundledLibraryMissing
        }
        return try load(directory: url)
    }

    /// Lädt alle .json-Dateien eines Ordners.
    public static func load(directory: URL) throws -> DeviceLibrary {
        let files = try FileManager.default
            .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var all: [DeviceSpec] = []
        var seen = Set<String>()
        for file in files {
            let library = try JSONDecoder().decode(LibraryFile.self, from: Data(contentsOf: file))
            for device in library.devices {
                guard seen.insert(device.id).inserted else { throw DeviceLibraryError.duplicateID(device.id) }
                all.append(device)
            }
        }
        return DeviceLibrary(devices: all)
    }

    public var manufacturers: [String] {
        Array(Set(devices.map(\.manufacturer))).sorted()
    }

    public func device(withID id: String) -> DeviceSpec? {
        devices.first { $0.id == id }
    }

    /// Suche über Hersteller, Modell und Kategorie. Mehrere Wörter müssen
    /// alle vorkommen; Groß-/Kleinschreibung und Umlaute werden ignoriert.
    public func search(_ query: String, category: DeviceCategory? = nil, manufacturer: String? = nil) -> [DeviceSpec] {
        let tokens = DeviceLibrary.normalize(query).split(separator: " ").map(String.init)
        return devices.indices.compactMap { i in
            let device = devices[i]
            if let category, device.category != category { return nil }
            if let manufacturer, device.manufacturer != manufacturer { return nil }
            let key = searchKeys[i]
            return tokens.allSatisfy { key.contains($0) } ? device : nil
        }
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "-", with: "")
    }
}
