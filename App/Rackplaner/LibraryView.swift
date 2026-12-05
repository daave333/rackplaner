import SwiftUI
import RackplanerKit

/// Durchsuchbare Gerätebibliothek in der Seitenleiste.
/// Geräte lassen sich per Drag and Drop in ein Rack ziehen oder mit + einbauen.
struct LibraryView: View {
    let onAdd: (DeviceSpec) -> Void

    @State private var query = ""
    @State private var category: DeviceCategory?
    @State private var manufacturer: String?
    @State private var onlyVerified = false

    private let library = AppLibrary.shared

    private var results: [DeviceSpec] {
        let found = library.search(query, category: category, manufacturer: manufacturer)
        return onlyVerified ? found.filter(\.verified) : found
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Picker("Gewerk", selection: $category) {
                        Text("Alle Gewerke").tag(DeviceCategory?.none)
                        ForEach(DeviceCategory.allCases, id: \.self) { Text($0.displayName).tag(Optional($0)) }
                    }
                    Picker("Hersteller", selection: $manufacturer) {
                        Text("Alle Hersteller").tag(String?.none)
                        ForEach(library.manufacturers, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                }
                .labelsHidden()
                Toggle("Nur geprüfte Daten", isOn: $onlyVerified)
                    .toggleStyle(.checkbox)
                    .font(.caption)
            }
            .padding(8)

            List(results) { device in
                LibraryRow(device: device, onAdd: onAdd)
                    .draggable(DragPayload.library(specID: device.id).string) {
                        Text(device.displayName)
                            .padding(6)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 4))
                    }
            }
            .overlay {
                if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }

            Text("\(results.count) Geräte · ziehen oder + zum Einbauen")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(6)
        }
        .searchable(text: $query, placement: .sidebar, prompt: "Geräte suchen")
        .navigationTitle("Bibliothek")
    }
}

private struct LibraryRow: View {
    let device: DeviceSpec
    let onAdd: (DeviceSpec) -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(device.model)
                    if device.verified {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                            .help("Daten mit Herstellerangaben abgeglichen")
                    } else {
                        Image(systemName: "questionmark.circle")
                            .foregroundStyle(.orange)
                            .help(device.notes ?? "Daten ungeprüft")
                    }
                }
                Text(details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                onAdd(device)
            } label: {
                Image(systemName: "plus.circle")
            }
            .buttonStyle(.borderless)
            .help("Ins ausgewählte Rack einbauen")
        }
        .contentShape(Rectangle())
    }

    private var details: String {
        var parts = [device.manufacturer, "\(device.heightUnits) HE"]
        if device.width != .full { parts.append(device.width.displayName) }
        if let kg = device.weightKG { parts.append(Formatters.kg(kg)) }
        return parts.joined(separator: " · ")
    }
}

/// Einheitliche Formatierung für Gewicht, Leistung usw.
enum Formatters {
    static func kg(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "de_DE"))) + " kg"
    }

    static func watts(_ value: Int) -> String { "\(value) W" }

    static func amps(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "de_DE"))) + " A"
    }
}
