import SwiftUI
import RackplanerKit

/// Inhalt eines Drag and Drop: ein Gerät aus der Bibliothek oder ein bereits
/// eingebautes Gerät. Wird als Text übertragen, damit kein eigener Typ registriert werden muss.
enum DragPayload {
    case library(specID: String)
    case mounted(rackID: UUID, deviceID: UUID, viewSide: RackSide)

    var string: String {
        switch self {
        case let .library(specID):
            return "rackplaner-lib|\(specID)"
        case let .mounted(rackID, deviceID, viewSide):
            return "rackplaner-dev|\(rackID.uuidString)|\(deviceID.uuidString)|\(viewSide.rawValue)"
        }
    }

    init?(_ string: String) {
        let parts = string.split(separator: "|").map(String.init)
        switch parts.first {
        case "rackplaner-lib" where parts.count == 2:
            self = .library(specID: parts[1])
        case "rackplaner-dev" where parts.count == 4:
            guard let rackID = UUID(uuidString: parts[1]),
                  let deviceID = UUID(uuidString: parts[2]),
                  let side = RackSide(rawValue: parts[3]) else { return nil }
            self = .mounted(rackID: rackID, deviceID: deviceID, viewSide: side)
        default:
            return nil
        }
    }
}

/// Wohin ein Gerät abgelegt wurde: Höheneinheit unter dem Mauszeiger und
/// horizontale Lage von 0 (links) bis 1 (rechts), bezogen auf die Vorderansicht.
struct DropTarget {
    var rackID: UUID
    var side: RackSide
    var unit: Int
    var fraction: Double
}

/// Zeichnet ein Rack von vorne oder hinten.
/// Von hinten sieht man die Rückseiten der vorne eingebauten Geräte
/// und die hinten eingebauten Geräte, seitenverkehrt.
struct RackView: View {
    let rack: Rack
    let side: RackSide
    var unitHeight: CGFloat = 22
    var bayWidth: CGFloat = 260
    var selectedDeviceID: UUID?
    /// Ohne Aktionen (z. B. im PDF) ist die Ansicht nicht bedienbar.
    var actions: RackViewActions?

    @State private var isTargeted = false

    static let railWidth: CGFloat = 24

    private var units: [Int] { Array((1...max(rack.heightUnits, 1)).reversed()) }
    private var flaggedIDs: Set<UUID> {
        Set(rack.warnings.filter { $0.severity == .error }.flatMap(\.deviceIDs))
    }

    var body: some View {
        VStack(spacing: 4) {
            Text(side.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(units, id: \.self) { unit in
                        HStack(spacing: 0) {
                            Text("\(unit)")
                                .font(.system(size: min(9, unitHeight * 0.5), design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: Self.railWidth)
                            Rectangle()
                                .fill(Color.primary.opacity(0.04))
                                .overlay(Rectangle().stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
                        }
                        .frame(height: unitHeight)
                    }
                }
                ForEach(visibleDevices) { device in
                    DeviceBlock(
                        device: device,
                        viewedFrom: side,
                        isSelected: device.id == selectedDeviceID,
                        isFlagged: flaggedIDs.contains(device.id),
                        compact: unitHeight < 16
                    )
                    .frame(width: width(of: device), height: CGFloat(max(device.spec.heightUnits, 1)) * unitHeight)
                    .modifier(DeviceInteraction(rack: rack, device: device, side: side, actions: actions))
                    .offset(x: Self.railWidth + xOffset(of: device),
                            y: CGFloat(rack.heightUnits - device.units.upperBound) * unitHeight)
                }
            }
            .frame(width: Self.railWidth + bayWidth, height: CGFloat(rack.heightUnits) * unitHeight, alignment: .topLeading)
            .clipped()
            .background(Color(white: 0.15).opacity(0.08))
            .overlay {
                if isTargeted {
                    RoundedRectangle(cornerRadius: 3).stroke(Color.accentColor, lineWidth: 2)
                }
            }
            .modifier(RackDropArea(rack: rack, side: side, unitHeight: unitHeight, bayWidth: bayWidth,
                                   actions: actions, isTargeted: $isTargeted))
        }
    }

    /// Geräte, die zumindest teilweise im Rack liegen.
    private var visibleDevices: [MountedDevice] {
        rack.devices.filter { $0.position <= rack.heightUnits && $0.units.upperBound >= 1 }
    }

    private func width(of device: MountedDevice) -> CGFloat {
        bayWidth / CGFloat(device.spec.width.slotsPerUnit)
    }

    /// Horizontale Lage; in der Rückansicht gespiegelt.
    private func xOffset(of device: MountedDevice) -> CGFloat {
        let slots = device.spec.width.slotsPerUnit
        let slot = min(max(device.slot, 0), slots - 1)
        let fromFrontLeft = CGFloat(slot) * width(of: device)
        return side == .front ? fromFrontLeft : bayWidth - fromFrontLeft - width(of: device)
    }
}

/// Was die Rackansicht auslösen kann.
struct RackViewActions {
    var select: (UUID) -> Void
    var drop: (DragPayload, DropTarget) -> Bool
    var remove: (UUID) -> Void
    var flip: (UUID) -> Void
}

private struct DeviceInteraction: ViewModifier {
    let rack: Rack
    let device: MountedDevice
    let side: RackSide
    let actions: RackViewActions?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let actions {
            content
                .contentShape(Rectangle())
                .onTapGesture { actions.select(device.id) }
                .draggable(DragPayload.mounted(rackID: rack.id, deviceID: device.id, viewSide: side).string) {
                    Text(device.displayName)
                        .padding(6)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 4))
                }
                .contextMenu {
                    Button(device.side == .front ? "Auf die Rückseite setzen" : "Auf die Vorderseite setzen") {
                        actions.flip(device.id)
                    }
                    Divider()
                    Button("Entfernen", role: .destructive) { actions.remove(device.id) }
                }
                .help(helpText)
        } else {
            content
        }
    }

    private var helpText: String {
        var lines = [device.spec.displayName]
        if let label = device.label, !label.isEmpty { lines.append(label) }
        lines.append(device.spec.verified ? "Daten geprüft" : "Daten ungeprüft")
        return lines.joined(separator: "\n")
    }
}

private struct RackDropArea: ViewModifier {
    let rack: Rack
    let side: RackSide
    let unitHeight: CGFloat
    let bayWidth: CGFloat
    let actions: RackViewActions?
    @Binding var isTargeted: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if let actions {
            content.dropDestination(for: String.self) { items, location in
                guard let item = items.first, let payload = DragPayload(item) else { return false }
                let row = Int(location.y / unitHeight)
                let unit = min(max(rack.heightUnits - row, 1), rack.heightUnits)
                var fraction = Double((location.x - RackView.railWidth) / bayWidth)
                fraction = min(max(fraction, 0), 0.999)
                if side == .rear { fraction = 0.999 - fraction }
                return actions.drop(payload, DropTarget(rackID: rack.id, side: side, unit: unit, fraction: fraction))
            } isTargeted: { targeted in
                isTargeted = targeted
            }
        } else {
            content
        }
    }
}

/// Ein einzelnes Gerät in der Rackansicht.
struct DeviceBlock: View {
    let device: MountedDevice
    let viewedFrom: RackSide
    var isSelected = false
    var isFlagged = false
    var compact = false

    /// true, wenn man auf die Rückseite des Geräts schaut.
    private var showsRearPanel: Bool { device.side != viewedFrom }

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(fill)
            .overlay(
                RoundedRectangle(cornerRadius: 2)
                    .stroke(borderColor, lineWidth: isSelected || isFlagged ? 2 : 0.5)
            )
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 3) {
                        Text(device.displayName)
                            .font(.system(size: compact ? 7 : 10, weight: .semibold))
                        if !device.spec.verified {
                            Text("ungeprüft")
                                .font(.system(size: compact ? 5 : 7))
                                .padding(.horizontal, 2)
                                .background(Color.orange.opacity(0.85), in: RoundedRectangle(cornerRadius: 2))
                        }
                    }
                    if showsRearPanel && !device.spec.rearConnectors.isEmpty && !compact && device.spec.heightUnits >= 1 {
                        Text(connectorSummary)
                            .font(.system(size: 8))
                            .opacity(0.8)
                    }
                }
                .lineLimit(1)
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
            }
    }

    private var borderColor: Color {
        if isFlagged { return .red }
        if isSelected { return .accentColor }
        return Color.black.opacity(0.5)
    }

    private var fill: Color {
        let base = Color(hex: device.spec.frontColor) ?? Color(white: 0.2)
        return showsRearPanel ? base.opacity(0.6) : base
    }

    private var connectorSummary: String {
        device.spec.rearConnectors.map { "\($0.count)× \($0.type)" }.joined(separator: "  ")
    }
}

extension Color {
    /// Erzeugt eine Farbe aus "#RRGGBB".
    init?(hex: String?) {
        guard var hex else { return nil }
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.count == 6, let value = Int(hex, radix: 16) else { return nil }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
