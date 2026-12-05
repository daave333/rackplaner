import Foundation

public enum ProjectCoderError: Error, Equatable, LocalizedError {
    case newerFormat(found: Int, supported: Int)

    public var errorDescription: String? {
        switch self {
        case let .newerFormat(found, supported):
            return "Diese Datei wurde mit einer neueren Rackplaner-Version erstellt (Format \(found), unterstützt bis \(supported)). Bitte die App aktualisieren."
        }
    }
}

/// Liest und schreibt .rackplan-Dateien (JSON).
public enum ProjectCoder {
    private struct VersionProbe: Decodable { var formatVersion: Int }

    public static func decode(_ data: Data) throws -> Project {
        let decoder = JSONDecoder()
        let version = try decoder.decode(VersionProbe.self, from: data).formatVersion
        guard version <= Project.currentFormatVersion else {
            throw ProjectCoderError.newerFormat(found: version, supported: Project.currentFormatVersion)
        }
        // Hier kommen später Umwandlungen für ältere Formatversionen hin.
        return try decoder.decode(Project.self, from: data)
    }

    public static func encode(_ project: Project) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(project)
    }
}
