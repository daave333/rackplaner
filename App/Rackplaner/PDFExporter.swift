import SwiftUI
import RackplanerKit

enum PDFExportError: Error, LocalizedError {
    case contextUnavailable

    var errorDescription: String? { "Der PDF-Kontext konnte nicht angelegt werden." }
}

/// Erzeugt ein PDF mit einer Seite pro Rack (A4 quer):
/// Vorder- und Rückansicht nebeneinander, Geräteliste, Summen und Warnungen.
@MainActor
enum PDFExporter {
    /// A4 quer in Punkt.
    static let pageSize = CGSize(width: 842, height: 595)

    static func makePDF(for project: Project) throws -> Data {
        let data = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)
        else { throw PDFExportError.contextUnavailable }

        for (index, rack) in project.racks.enumerated() {
            let page = RackPrintPage(project: project, rack: rack, pageNumber: index + 1, pageCount: project.racks.count)
            let renderer = ImageRenderer(content: page)
            renderer.proposedSize = ProposedViewSize(pageSize)
            renderer.render { _, draw in
                context.beginPDFPage(nil)
                draw(context)
                context.endPDFPage()
            }
        }
        context.closePDF()
        return data as Data
    }
}

/// Eine Druckseite für ein Rack.
struct RackPrintPage: View {
    let project: Project
    let rack: Rack
    let pageNumber: Int
    let pageCount: Int

    private let margin: CGFloat = 28
    private let headerHeight: CGFloat = 70
    private let footerHeight: CGFloat = 50
    private let bayWidth: CGFloat = 190

    private var unitHeight: CGFloat {
        let available = PDFExporter.pageSize.height - 2 * margin - headerHeight - footerHeight - 20
        return min(20, available / CGFloat(max(rack.heightUnits, 1)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            HStack(alignment: .top, spacing: 18) {
                RackView(rack: rack, side: .front, unitHeight: unitHeight, bayWidth: bayWidth)
                RackView(rack: rack, side: .rear, unitHeight: unitHeight, bayWidth: bayWidth)
                deviceList
            }
            Spacer(minLength: 0)
            footer
        }
        .padding(margin)
        .frame(width: PDFExporter.pageSize.width, height: PDFExporter.pageSize.height, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Color.black)
        .environment(\.colorScheme, .light)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(project.info.name).font(.system(size: 16, weight: .bold))
                Spacer()
                Text(projectDetails).font(.system(size: 9)).foregroundStyle(.secondary)
            }
            Text(rack.name).font(.system(size: 13, weight: .semibold))
            RackSummaryLine(rack: rack)
        }
        .frame(height: headerHeight, alignment: .topLeading)
    }

    private var projectDetails: String {
        [project.info.event, project.info.date, project.info.author.map { "Erstellt von \($0)" }]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private var sortedDevices: [MountedDevice] {
        rack.devices.sorted {
            $0.units.upperBound == $1.units.upperBound
                ? ($0.side == $1.side ? $0.slot < $1.slot : $0.side == .front)
                : $0.units.upperBound > $1.units.upperBound
        }
    }

    private let maxRows = 34

    private var deviceList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 2) {
                GridRow {
                    Text("HE")
                    Text("Gerät")
                    Text("Seite")
                    Text("kg").gridColumnAlignment(.trailing)
                    Text("W").gridColumnAlignment(.trailing)
                }
                .font(.system(size: 8, weight: .semibold))
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(sortedDevices.prefix(maxRows)) { device in
                    GridRow {
                        Text(unitText(device))
                        Text(device.displayName + (device.spec.verified ? "" : " *"))
                            .lineLimit(1)
                        Text(device.side == .front ? "vorne" : "hinten")
                        Text(device.spec.weightKG.map { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") } ?? "–")
                        Text(device.spec.powerW.map(String.init) ?? "–")
                    }
                    .font(.system(size: 8))
                }
            }
            if sortedDevices.count > maxRows {
                Text("… und \(sortedDevices.count - maxRows) weitere Geräte")
                    .font(.system(size: 8))
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func unitText(_ device: MountedDevice) -> String {
        let units = device.units
        return units.count == 1 ? "\(units.lowerBound)" : "\(units.lowerBound)–\(units.upperBound)"
    }

    private var footer: some View {
        let warnings = rack.warnings.filter { $0.severity > .info }
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(warnings.prefix(3)) { warning in
                Text("⚠︎ " + warning.message).font(.system(size: 8))
            }
            HStack {
                Text("* Daten ungeprüft. Gewicht und Leistung ohne fehlende Angaben.")
                Spacer()
                Text("Seite \(pageNumber) von \(pageCount) · Rackplaner")
            }
            .font(.system(size: 7))
            .foregroundStyle(.secondary)
        }
        .frame(height: footerHeight, alignment: .bottomLeading)
    }
}
