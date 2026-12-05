import Foundation

/// Allgemeine Angaben zum Projekt.
public struct ProjectInfo: Codable, Equatable, Sendable {
    public var name: String
    public var event: String?
    /// Datum der Veranstaltung im Format JJJJ-MM-TT.
    public var date: String?
    public var author: String?
    public var notes: String?

    public init(name: String, event: String? = nil, date: String? = nil, author: String? = nil, notes: String? = nil) {
        self.name = name
        self.event = event
        self.date = date
        self.author = author
        self.notes = notes
    }
}

/// Ein Rackplan-Projekt, so wie es in einer .rackplan-Datei steht.
public struct Project: Codable, Equatable, Sendable {
    /// Version des Dateiformats. Bei Änderungen am Format erhöhen und
    /// in `ProjectCoder` eine Umwandlung für alte Dateien ergänzen.
    public static let currentFormatVersion = 1

    public var formatVersion: Int
    public var info: ProjectInfo
    public var racks: [Rack]

    public init(info: ProjectInfo, racks: [Rack] = []) {
        self.formatVersion = Project.currentFormatVersion
        self.info = info
        self.racks = racks
    }

    /// Ein neues, leeres Projekt mit einem Standard-Rack.
    public static func newProject() -> Project {
        Project(
            info: ProjectInfo(name: "Neues Projekt"),
            racks: [Rack(name: "Rack 1", heightUnits: 12, kind: .flightcase)]
        )
    }
}
