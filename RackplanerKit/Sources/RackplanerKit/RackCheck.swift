import Foundation

/// Ein Hinweis zu einem Rack, z. B. zu schwer oder ein Gerät zu tief.
public struct RackWarning: Hashable, Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case outsideRack, overlapping, tooDeep, overLoad, overPower, missingData, unverified
    }

    public enum Severity: Int, Comparable, Sendable {
        case info, warning, error
        public static func < (a: Severity, b: Severity) -> Bool { a.rawValue < b.rawValue }
    }

    public var kind: Kind
    public var severity: Severity
    public var message: String
    /// Betroffene Geräte, falls die Warnung bestimmte Geräte betrifft.
    public var deviceIDs: [UUID]

    public var id: String { "\(kind.rawValue):\(message)" }
}

extension Rack {
    /// Prüft das Rack und liefert alle Hinweise, die schwersten zuerst.
    public var warnings: [RackWarning] {
        var result: [RackWarning] = []

        // Geräte außerhalb des Racks, z. B. nachdem die Höhe verkleinert wurde.
        let outside = devices.filter { $0.position < 1 || $0.units.upperBound > heightUnits }
        for device in outside {
            result.append(RackWarning(kind: .outsideRack, severity: .error,
                                      message: "\(device.displayName) ragt über das Rack hinaus.",
                                      deviceIDs: [device.id]))
        }

        // Überlappungen, z. B. nachdem die Tiefe verkleinert wurde.
        var reported = Set<UUID>()
        for device in devices where !reported.contains(device.id) {
            if !canPlace(device.spec, at: device.position, side: device.side, slot: device.slot, ignoring: device.id),
               !outside.contains(where: { $0.id == device.id }) {
                let others = devices.filter { other in
                    other.id != device.id && other.units.overlaps(device.units) && other.columns.overlaps(device.columns)
                }
                reported.insert(device.id)
                others.forEach { reported.insert($0.id) }
                let names = ([device] + others).map(\.displayName).joined(separator: ", ")
                result.append(RackWarning(kind: .overlapping, severity: .error,
                                          message: "Geräte überschneiden sich: \(names).",
                                          deviceIDs: [device.id] + others.map(\.id)))
            }
        }

        if let rackDepth = depthMM {
            for device in devices {
                if let depth = device.spec.depthMM, depth > rackDepth {
                    result.append(RackWarning(kind: .tooDeep, severity: .error,
                                              message: "\(device.displayName) ist \(depth) mm tief, das Rack nur \(rackDepth) mm.",
                                              deviceIDs: [device.id]))
                }
            }
        }

        if let maxLoad = maxLoadKG, devicesWeightKG > maxLoad {
            result.append(RackWarning(kind: .overLoad, severity: .error,
                                      message: "Zuladung überschritten: \(Rack.format(kg: devicesWeightKG)) bei maximal \(Rack.format(kg: maxLoad)).",
                                      deviceIDs: []))
        }

        if totalPowerW > Rack.powerLimitW {
            result.append(RackWarning(kind: .overPower, severity: .warning,
                                      message: "\(totalPowerW) W liegen über 16 A an 230 V (\(Rack.powerLimitW) W). Stromversorgung aufteilen.",
                                      deviceIDs: []))
        }

        let noWeight = devices.filter { $0.spec.weightKG == nil }
        if !noWeight.isEmpty {
            result.append(RackWarning(kind: .missingData, severity: .info,
                                      message: "Gewicht fehlt bei \(noWeight.count) \(noWeight.count == 1 ? "Gerät" : "Geräten"), die Summe ist zu niedrig.",
                                      deviceIDs: noWeight.map(\.id)))
        }
        let noPower = devices.filter { $0.spec.powerW == nil && $0.spec.category != .accessory }
        if !noPower.isEmpty {
            result.append(RackWarning(kind: .missingData, severity: .info,
                                      message: "Leistung fehlt bei \(noPower.count) \(noPower.count == 1 ? "Gerät" : "Geräten"), die Summe ist zu niedrig.",
                                      deviceIDs: noPower.map(\.id)))
        }

        let unverified = devices.filter { !$0.spec.verified }
        if !unverified.isEmpty {
            result.append(RackWarning(kind: .unverified, severity: .info,
                                      message: "\(unverified.count) \(unverified.count == 1 ? "Gerät hat" : "Geräte haben") ungeprüfte Daten.",
                                      deviceIDs: unverified.map(\.id)))
        }

        return result.sorted { $0.severity > $1.severity }
    }

    static func format(kg: Double) -> String {
        String(format: "%.1f kg", kg).replacingOccurrences(of: ".", with: ",")
    }
}
