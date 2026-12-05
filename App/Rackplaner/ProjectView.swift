import SwiftUI
import RackplanerKit

/// Hauptfenster eines Projekts: Bibliothek links, Racks rechts.
struct ProjectView: View {
    @Binding var document: RackplanDocument
    @State private var selectedRackID: Rack.ID?
    @State private var insertSide: RackSide = .front
    @State private var message: String?

    var body: some View {
        NavigationSplitView {
            LibraryView(onAdd: add)
                .navigationSplitViewColumnWidth(min: 260, ideal: 300)
        } detail: {
            ScrollView([.horizontal, .vertical]) {
                HStack(alignment: .top, spacing: 40) {
                    ForEach($document.project.racks) { $rack in
                        RackColumn(rack: $rack, isSelected: rack.id == currentRackID)
                            .onTapGesture { selectedRackID = rack.id }
                    }
                }
                .padding(24)
            }
            .overlay(alignment: .bottom) {
                if let message {
                    Text(message)
                        .padding(8)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                        .padding()
                }
            }
        }
        .navigationTitle(document.project.info.name)
        .toolbar {
            ToolbarItem {
                Picker("Einbauseite", selection: $insertSide) {
                    ForEach(RackSide.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            ToolbarItem {
                Button("Rack hinzufügen", systemImage: "plus.rectangle.on.rectangle", action: addRack)
            }
        }
    }

    private var currentRackID: Rack.ID? {
        selectedRackID ?? document.project.racks.first?.id
    }

    private func addRack() {
        let rack = Rack(name: "Rack \(document.project.racks.count + 1)", heightUnits: 12)
        document.project.racks.append(rack)
        selectedRackID = rack.id
    }

    /// Fügt ein Gerät an der obersten freien Stelle des ausgewählten Racks ein.
    /// Drag and Drop folgt im Prototyp.
    private func add(_ spec: DeviceSpec) {
        guard let index = document.project.racks.firstIndex(where: { $0.id == currentRackID }) else {
            message = "Bitte zuerst ein Rack anlegen."
            return
        }
        let rack = document.project.racks[index]
        guard let position = rack.firstFreePosition(for: spec, side: insertSide) else {
            message = "Kein Platz mehr in \(rack.name) für \(spec.displayName)."
            return
        }
        document.project.racks[index].devices.append(MountedDevice(spec: spec, position: position, side: insertSide))
        message = nil
    }
}

/// Ein Rack mit Vorder- und Rückansicht nebeneinander.
private struct RackColumn: View {
    @Binding var rack: Rack
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Name", text: $rack.name)
                .textFieldStyle(.plain)
                .font(.headline)
            Text("\(rack.heightUnits) HE · \(rack.kind.displayName) · vorne \(rack.usedUnits(on: .front)) HE belegt")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 24) {
                RackView(rack: rack, side: .front)
                RackView(rack: rack, side: .rear)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2)
        )
        .contentShape(Rectangle())
    }
}
