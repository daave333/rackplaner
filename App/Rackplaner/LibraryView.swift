import SwiftUI
import RackplanerKit

/// Durchsuchbare Gerätebibliothek in der Seitenleiste.
struct LibraryView: View {
    let onAdd: (DeviceSpec) -> Void

    @State private var query = ""
    @State private var category: DeviceCategory?
    @State private var manufacturer: String?

    private let library = AppLibrary.shared

    private var results: [DeviceSpec] {
        library.search(query, category: category, manufacturer: manufacturer)
    }

    var body: some View {
        VStack(spacing: 0) {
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
            .padding(8)

            List(results) { device in
                HStack {
                    VStack(alignment: .leading) {
                        Text(device.model)
                        Text("\(device.manufacturer) · \(device.heightUnits) HE")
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
            }
            .overlay {
                if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
        .searchable(text: $query, placement: .sidebar, prompt: "Geräte suchen")
        .navigationTitle("Bibliothek")
    }
}
