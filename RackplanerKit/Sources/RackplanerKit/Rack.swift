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
    /// Horizontaler Platz bei Geräten mit halber oder Drittel-Breite,
    /// gezählt ab 0 von links in der Vorderansicht. Bei voller Breite immer 0.
    public var slot: Int
    public var label: String?
    public var notes: String?

    public init(id: UUID = UUID(), spec: DeviceSpec, position: Int, side: RackSide = .front, slot: Int = 0, label: String? = nil, notes: String? = nil) {
        self.id = id
        self.spec = spec
        self.position = position
        self.side = side
        self.slot = slot
        self.label = label
        self.notes = notes
    }

    private enum CodingKeys: String, CodingKey {
        case id, spec, position, side, slot, label, notes
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        spec = try c.decode(DeviceSpec.self, forKey: .spec)
        position = try c.decode(Int.self, forKey: .position)
        side = try c.decode(RackSide.self, forKey: .side)
        slot = try c.decodeIfPresent(Int.self, forKey: .slot) ?? 0
        label = try c.decodeIfPresent(String.self, forKey: .label)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
    }

    /// Belegte Höheneinheiten, z. B. 3...4 für ein 2-HE-Gerät auf Position 3.
    public var units: ClosedRange<Int> { position...(position + max(spec.heightUnits, 1) - 1) }

    /// Belegter Bereich in Sechsteln der Rackbreite, von links in der Vorderansicht.
    var columns: Range<Int> { Rack.columns(for: spec.width, slot: slot) }

    public var displayName: String {
        if let label, !label.isEmpty { return label }
        return spec.displayName
    }
}

public struct Rack: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var heightUnits: Int
    /// Nutzbare Einbautiefe in mm, falls bekannt.
    public var depthMM: Int?
    public var kind: RackKind
    /// Leergewicht von Case oder Schrank in kg.
    public var caseWeightKG: Double?
    /// Zulässige Zuladung in kg, falls bekannt.
    public var maxLoadKG: Double?
    public var devices: [MountedDevice]

    public init(
        id: UUID = UUID(),
        name: String,
        heightUnits: Int,
        depthMM: Int? = nil,
        kind: RackKind = .flightcase,
        caseWeightKG: Double? = nil,
        maxLoadKG: Double? = nil,
        devices: [MountedDevice] = []
    ) {
        self.id = id
        self.name = name
        self.heightUnits = heightUnits
        self.depthMM = depthMM
        self.kind = kind
        self.caseWeightKG = caseWeightKG
        self.maxLoadKG = maxLoadKG
        self.devices = devices
    }

    public func devices(mountedOn side: RackSide) -> [MountedDevice] {
        devices.filter { $0.side == side }
    }

    public func device(withID id: MountedDevice.ID) -> MountedDevice? {
        devices.first { $0.id == id }
    }

    static func columns(for width: RackWidth, slot: Int) -> Range<Int> {
        let start = min(max(slot, 0), width.slotsPerUnit - 1) * width.sixths
        return start..<(start + width.sixths)
    }

    // MARK: - Platz prüfen

    /// Prüft, ob ein Gerät an der Position passt.
    /// Geräte auf derselben Seite dürfen sich nicht überlappen; Geräte mit halber
    /// oder Drittel-Breite dürfen nebeneinander sitzen. Geräte von gegenüberliegenden
    /// Seiten dürfen sich nur überlappen, wenn beide Tiefen bekannt sind und
    /// zusammen in die Rack-Tiefe passen.
    public func canPlace(_ spec: DeviceSpec, at position: Int, side: RackSide, slot: Int = 0, ignoring ignoredID: UUID? = nil) -> Bool {
        let height = max(spec.heightUnits, 1)
        guard position >= 1, position + height - 1 <= heightUnits else { return false }
        guard slot >= 0, slot < spec.width.slotsPerUnit else { return false }
        let units = position...(position + height - 1)
        let columns = Rack.columns(for: spec.width, slot: slot)

        for other in devices where other.id != ignoredID && other.units.overlaps(units) && other.columns.overlaps(columns) {
            if other.side == side { return false }
            guard let rackDepth = depthMM,
                  let a = spec.depthMM,
                  let b = other.spec.depthMM,
                  a + b <= rackDepth
            else { return false }
        }
        return true
    }

    /// Erste freie Stelle von oben (und von links), an der das Gerät passt.
    public func firstFreeSpot(for spec: DeviceSpec, side: RackSide) -> (position: Int, slot: Int)? {
        let height = max(spec.heightUnits, 1)
        guard heightUnits >= height else { return nil }
        for position in stride(from: heightUnits - height + 1, through: 1, by: -1) {
            for slot in 0..<spec.width.slotsPerUnit where canPlace(spec, at: position, side: side, slot: slot) {
                return (position, slot)
            }
        }
        return nil
    }

    /// Erste freie Position von oben, an der das Gerät passt.
    public func firstFreePosition(for spec: DeviceSpec, side: RackSide) -> Int? {
        firstFreeSpot(for: spec, side: side)?.position
    }

    // MARK: - Bearbeiten

    /// Baut ein Gerät an der angegebenen Stelle ein. Gibt das eingebaute Gerät zurück
    /// oder nil, wenn dort kein Platz ist.
    @discardableResult
    public mutating func insert(_ spec: DeviceSpec, at position: Int, side: RackSide, slot: Int = 0) -> MountedDevice? {
        guard canPlace(spec, at: position, side: side, slot: slot) else { return nil }
        let device = MountedDevice(spec: spec, position: position, side: side, slot: slot)
        devices.append(device)
        return device
    }

    /// Baut ein Gerät an der ersten freien Stelle von oben ein.
    @discardableResult
    public mutating func insertAtFirstFreeSpot(_ spec: DeviceSpec, side: RackSide) -> MountedDevice? {
        guard let spot = firstFreeSpot(for: spec, side: side) else { return nil }
        return insert(spec, at: spot.position, side: side, slot: spot.slot)
    }

    /// Verschiebt ein eingebautes Gerät. Gibt false zurück, wenn das Ziel belegt ist.
    @discardableResult
    public mutating func move(_ id: MountedDevice.ID, to position: Int, side: RackSide, slot: Int = 0) -> Bool {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return false }
        guard canPlace(devices[index].spec, at: position, side: side, slot: slot, ignoring: id) else { return false }
        devices[index].position = position
        devices[index].side = side
        devices[index].slot = slot
        return true
    }

    /// Entfernt ein Gerät und gibt es zurück, z. B. um es in ein anderes Rack zu verschieben.
    @discardableResult
    public mutating func remove(_ id: MountedDevice.ID) -> MountedDevice? {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return nil }
        return devices.remove(at: index)
    }

    /// Nimmt ein Gerät aus einem anderen Rack auf, mit derselben ID.
    @discardableResult
    public mutating func adopt(_ device: MountedDevice, at position: Int, side: RackSide, slot: Int = 0) -> Bool {
        guard canPlace(device.spec, at: position, side: side, slot: slot) else { return false }
        var moved = device
        moved.position = position
        moved.side = side
        moved.slot = slot
        devices.append(moved)
        return true
    }

    // MARK: - Summen

    /// Belegte Höheneinheiten auf einer Seite. Halbe und Drittel-Geräte
    /// nebeneinander zählen zusammen nur einmal.
    public func usedUnits(on side: RackSide) -> Int {
        var used = Set<Int>()
        for device in devices(mountedOn: side) {
            used.formUnion(device.units)
        }
        return used.filter { (1...max(heightUnits, 1)).contains($0) }.count
    }

    /// Gewicht der Geräte mit bekanntem Gewicht.
    public var devicesWeightKG: Double {
        devices.compactMap { $0.spec.weightKG }.reduce(0, +)
    }

    /// Gesamtgewicht aus Geräten und Leergewicht des Cases.
    public var totalWeightKG: Double {
        devicesWeightKG + (caseWeightKG ?? 0)
    }

    public var totalPowerW: Int {
        devices.compactMap { $0.spec.powerW }.reduce(0, +)
    }

    /// Stromaufnahme in Ampere bei 230 V.
    public var totalCurrentA: Double {
        Double(totalPowerW) / Rack.mainsVoltage
    }

    public static let mainsVoltage = 230.0
    /// Grenze einer Schuko- bzw. 16-A-Zuleitung.
    public static let powerLimitW = 3680
}
