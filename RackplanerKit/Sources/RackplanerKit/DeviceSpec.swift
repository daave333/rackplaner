import Foundation

/// Gewerk bzw. Kategorie eines Geräts.
public enum DeviceCategory: String, Codable, CaseIterable, Sendable {
    case audio, light, video, network, power, accessory

    public var displayName: String {
        switch self {
        case .audio: return "Audio"
        case .light: return "Licht"
        case .video: return "Video"
        case .network: return "Netzwerk"
        case .power: return "Strom"
        case .accessory: return "Zubehör"
        }
    }
}

/// Breite im 19"-Rack.
public enum RackWidth: String, Codable, CaseIterable, Sendable {
    case full, half, third

    /// Anzahl der Geräte dieser Breite, die nebeneinander in eine Höheneinheit passen.
    public var slotsPerUnit: Int {
        switch self {
        case .full: return 1
        case .half: return 2
        case .third: return 3
        }
    }

    /// Belegte Breite in Sechsteln der Rackbreite (6 = volle Breite).
    var sixths: Int { 6 / slotsPerUnit }

    public var displayName: String {
        switch self {
        case .full: return "19 Zoll"
        case .half: return "Halbe Breite"
        case .third: return "Drittel-Breite"
        }
    }
}

/// Ein Anschluss (oder eine Gruppe gleicher Anschlüsse) auf der Geräterückseite.
public struct Connector: Codable, Hashable, Sendable {
    public var type: String
    public var label: String?
    public var count: Int

    public init(type: String, label: String? = nil, count: Int = 1) {
        self.type = type
        self.label = label
        self.count = count
    }
}

/// Technische Daten eines Geräts, wie sie in der Bibliothek stehen.
/// Ein Projekt speichert für jedes verbaute Gerät eine Kopie davon.
public struct DeviceSpec: Codable, Hashable, Identifiable, Sendable {
    /// Stabile ID, z. B. "shure.ulxd4q".
    public var id: String
    public var manufacturer: String
    public var model: String
    public var category: DeviceCategory
    /// Höhe in Höheneinheiten (HE / U).
    public var heightUnits: Int
    public var width: RackWidth
    public var depthMM: Int?
    public var weightKG: Double?
    public var powerW: Int?
    public var rearConnectors: [Connector]
    /// Frontfarbe als Hex-Wert, z. B. "#1C1C1E".
    public var frontColor: String?
    /// true, wenn die Werte mit dem Datenblatt des Herstellers abgeglichen sind.
    public var verified: Bool
    /// Herkunft der Daten, z. B. URL des Datenblatts.
    public var source: String?
    /// Hinweise zu den Daten, z. B. was noch zu prüfen ist.
    public var notes: String?

    public init(
        id: String,
        manufacturer: String,
        model: String,
        category: DeviceCategory,
        heightUnits: Int,
        width: RackWidth = .full,
        depthMM: Int? = nil,
        weightKG: Double? = nil,
        powerW: Int? = nil,
        rearConnectors: [Connector] = [],
        frontColor: String? = nil,
        verified: Bool = false,
        source: String? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.manufacturer = manufacturer
        self.model = model
        self.category = category
        self.heightUnits = heightUnits
        self.width = width
        self.depthMM = depthMM
        self.weightKG = weightKG
        self.powerW = powerW
        self.rearConnectors = rearConnectors
        self.frontColor = frontColor
        self.verified = verified
        self.source = source
        self.notes = notes
    }

    private enum CodingKeys: String, CodingKey {
        case id, manufacturer, model, category, heightUnits, width, depthMM
        case weightKG, powerW, rearConnectors, frontColor, verified, source, notes
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        manufacturer = try c.decode(String.self, forKey: .manufacturer)
        model = try c.decode(String.self, forKey: .model)
        category = try c.decode(DeviceCategory.self, forKey: .category)
        heightUnits = try c.decode(Int.self, forKey: .heightUnits)
        width = try c.decodeIfPresent(RackWidth.self, forKey: .width) ?? .full
        depthMM = try c.decodeIfPresent(Int.self, forKey: .depthMM)
        weightKG = try c.decodeIfPresent(Double.self, forKey: .weightKG)
        powerW = try c.decodeIfPresent(Int.self, forKey: .powerW)
        rearConnectors = try c.decodeIfPresent([Connector].self, forKey: .rearConnectors) ?? []
        frontColor = try c.decodeIfPresent(String.self, forKey: .frontColor)
        verified = try c.decodeIfPresent(Bool.self, forKey: .verified) ?? false
        source = try c.decodeIfPresent(String.self, forKey: .source)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
    }

    public var displayName: String { "\(manufacturer) \(model)" }
}
