import SwiftUI
import RackplanerKit

/// Zeichnet ein Rack von vorne oder hinten.
/// Von hinten sieht man die Rückseiten der vorne eingebauten Geräte
/// und die hinten eingebauten Geräte.
struct RackView: View {
    let rack: Rack
    let side: RackSide

    static let unitHeight: CGFloat = 22
    static let bayWidth: CGFloat = 260
    static let railWidth: CGFloat = 24

    private var units: [Int] { Array((1...max(rack.heightUnits, 1)).reversed()) }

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
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: Self.railWidth)
                            Rectangle()
                                .fill(Color.primary.opacity(0.04))
                                .overlay(Rectangle().stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
                        }
                        .frame(height: Self.unitHeight)
                    }
                }
                ForEach(rack.devices) { device in
                    DeviceBlock(device: device, viewedFrom: side)
                        .frame(width: width(of: device), height: CGFloat(max(device.spec.heightUnits, 1)) * Self.unitHeight)
                        .offset(x: Self.railWidth, y: CGFloat(rack.heightUnits - device.units.upperBound) * Self.unitHeight)
                }
            }
            .frame(width: Self.railWidth + Self.bayWidth, height: CGFloat(rack.heightUnits) * Self.unitHeight)
            .background(Color(white: 0.15).opacity(0.08))
        }
    }

    private func width(of device: MountedDevice) -> CGFloat {
        switch device.spec.width {
        case .full: return Self.bayWidth
        case .half: return Self.bayWidth / 2
        case .third: return Self.bayWidth / 3
        }
    }
}

/// Ein einzelnes Gerät in der Rackansicht.
struct DeviceBlock: View {
    let device: MountedDevice
    let viewedFrom: RackSide

    /// true, wenn man auf die Rückseite des Geräts schaut.
    private var showsRearPanel: Bool { device.side != viewedFrom }

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(fill)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.black.opacity(0.5), lineWidth: 0.5))
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(device.label ?? device.spec.displayName)
                        .font(.system(size: 10, weight: .semibold))
                    if showsRearPanel && !device.spec.rearConnectors.isEmpty {
                        Text(connectorSummary)
                            .font(.system(size: 8))
                            .opacity(0.8)
                    }
                }
                .lineLimit(1)
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
            }
            .help(device.spec.displayName)
    }

    private var fill: Color {
        let base = Color(hex: device.spec.frontColor) ?? Color(white: 0.2)
        return showsRearPanel ? base.opacity(0.7) : base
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
