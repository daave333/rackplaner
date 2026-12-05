import Foundation

public enum RackKind: String, Codable, CaseIterable, Sendable {
    case flightcase, cabinet, openFrame

    public var displayName: String {
        switch self {
        case .flightcase: return "Flightcase"
        case .cabinet: return "Schrank"
        case .openFrame: return "Offenes Gestell"
        }
    }
}

/// Von welcher Seite ein Gerät eingebaut ist.
public enum RackSide: String, Codable, CaseIterable, Sendable {
    case front, rear

    public var opposite: RackSide { self == .front ? .rear : .front }

    public var displayName: String { self == .front ? "Vorderseite" : "Rückseite" }
}

/// Ein im Rack verbautes Gerät.
public struct MountedDevice: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    /// Kopie der Bibliotheksdaten zum Zeitpunkt des Einbaus.
    public var spec: DeviceSpec
    /// Unterste belegte Höheneinheit, gezählt ab 1 von unten.
    public var position: Int
    public var side: RackSide
    public var label: String?
    public var notes: String?

    public init(id: UUID = UUID(), spec: DeviceSpec, position: Int, side: RackSide = .front, label: String? = nil, notes: String? = nil) {
        self.id = id
        self.spec = spec
        self.position = position
        self.side = side
        self.label = label
        self.notes = notes
    }

    /// Belegte Höheneinheiten, z. B. 3...4 für ein 2-HE-Gerät auf Position 3.
    public var units: ClosedRange<Int> { position...(position + max(spec.heightUnits, 1) - 1) }
}

public struct Rack: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var heightUnits: Int
    /// Nutzbare Einbautiefe in mm, falls bekannt.
    public var depthMM: Int?
    public var kind: RackKind
    public var devices: [MountedDevice]

    public init(id: UUID = UUID(), name: String, heightUnits: Int, depthMM: Int? = nil, kind: RackKind = .flightcase, devices: [MountedDevice] = []) {
        self.id = id
        self.name = name
        self.heightUnits = heightUnits
        self.depthMM = depthMM
        self.kind = kind
        self.devices = devices
    }

    public func devices(mountedOn side: RackSide) -> [MountedDevice] {
        devices.filter { $0.side == side }
    }

    /// Prüft, ob ein Gerät an der Position passt.
    /// Geräte auf derselben Seite dürfen sich nicht überlappen. Geräte von
    /// gegenüberliegenden Seiten nur, wenn beide Tiefen bekannt sind und
    /// zusammen in die Rack-Tiefe passen.
    public func canPlace(_ spec: DeviceSpec, at position: Int, side: RackSide, ignoring ignoredID: UUID? = nil) -> Bool {
        let height = max(spec.heightUnits, 1)
        guard position >= 1, position + height - 1 <= heightUnits else { return false }
        let units = position...(position + height - 1)

        for other in devices where other.id != ignoredID && other.units.overlaps(units) {
            if other.side == side { return false }
            guard let rackDepth = depthMM,
                  let a = spec.depthMM,
                  let b = other.spec.depthMM,
                  a + b <= rackDepth
            else { return false }
        }
        return true
    }

    /// Erste freie Position von oben, an der das Gerät passt.
    public func firstFreePosition(for spec: DeviceSpec, side: RackSide) -> Int? {
        let height = max(spec.heightUnits, 1)
        guard heightUnits >= height else { return nil }
        return stride(from: heightUnits - height + 1, through: 1, by: -1)
            .first { canPlace(spec, at: $0, side: side) }
    }

    /// Belegte Höheneinheiten auf einer Seite.
    public func usedUnits(on side: RackSide) -> Int {
        devices(mountedOn: side).reduce(0) { $0 + max($1.spec.heightUnits, 1) }
    }

    public var totalWeightKG: Double {
        devices.compactMap { $0.spec.weightKG }.reduce(0, +)
    }

    public var totalPowerW: Int {
        devices.compactMap { $0.spec.powerW }.reduce(0, +)
    }
}
