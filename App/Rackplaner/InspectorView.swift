import SwiftUI
import RackplanerKit

/// Rechte Seitenleiste: ausgewähltes Gerät, Rack-Eigenschaften mit Summen und Warnungen, Projektangaben.
struct InspectorView: View {
    @Binding var project: Project
    let rackID: Rack.ID?
    let deviceID: MountedDevice.ID?
    let onRemoveDevice: (MountedDevice.ID) -> Void
    let onRemoveRack: (Rack.ID) -> Void

    @State private var confirmsRackRemoval = false

    private var rackIndex: Int? { project.racks.firstIndex { $0.id == rackID } }

    var body: some View {
        Form {
            if let rackIndex, let rackID {
                let rack = project.racks[rackIndex]
                if let deviceID, let device = rack.device(withID: deviceID) {
                    DeviceSection(
                        device: deviceBinding(rackID: rackID, device: device),
                        onRemove: { onRemoveDevice(deviceID) }
                    )
                }
                RackSection(rack: rackBinding(rack))
                WarningsSection(rack: rack)
                Section {
                    Button("Rack löschen …", role: .destructive) { confirmsRackRemoval = true }
                        .confirmationDialog("„\(rack.name)“ mit allen Geräten löschen?",
                                            isPresented: $confirmsRackRemoval) {
                            Button("Löschen", role: .destructive) { onRemoveRack(rackID) }
                        }
                }
            }
            ProjectSection(info: $project.info)
        }
        .formStyle(.grouped)
    }

    /// Bindungen über die ID statt über den Index, damit nichts abstürzt,
    /// wenn ein Gerät oder Rack gerade entfernt wird.
    private func rackBinding(_ fallback: Rack) -> Binding<Rack> {
        Binding(
            get: { project.racks.first { $0.id == fallback.id } ?? fallback },
            set: { newValue in
                if let index = project.racks.firstIndex(where: { $0.id == newValue.id }) {
                    project.racks[index] = newValue
                }
            }
        )
    }

    private func deviceBinding(rackID: Rack.ID, device fallback: MountedDevice) -> Binding<MountedDevice> {
        Binding(
            get: { project.racks.first { $0.id == rackID }?.device(withID: fallback.id) ?? fallback },
            set: { newValue in
                guard let r = project.racks.firstIndex(where: { $0.id == rackID }),
                      let d = project.racks[r].devices.firstIndex(where: { $0.id == newValue.id }) else { return }
                project.racks[r].devices[d] = newValue
            }
        )
    }
}

private struct DeviceSection: View {
    @Binding var device: MountedDevice
    let onRemove: () -> Void

    var body: some View {
        Section("Gerät") {
            LabeledContent("Modell", value: device.spec.displayName)
            TextField("Beschriftung", text: Binding(
                get: { device.label ?? "" },
                set: { device.label = $0.isEmpty ? nil : $0 }
            ), prompt: Text("z. B. Funk 1–4"))
            LabeledContent("Position", value: positionText)
            LabeledContent("Seite", value: device.side.displayName)
            LabeledContent("Höhe", value: "\(device.spec.heightUnits) HE, \(device.spec.width.displayName)")
            if let depth = device.spec.depthMM { LabeledContent("Tiefe", value: "\(depth) mm") }
            if let kg = device.spec.weightKG { LabeledContent("Gewicht", value: Formatters.kg(kg)) }
            if let watts = device.spec.powerW { LabeledContent("Leistung", value: Formatters.watts(watts)) }
            LabeledContent("Daten") {
                if device.spec.verified {
                    Label("geprüft", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                } else {
                    Label("ungeprüft", systemImage: "questionmark.circle").foregroundStyle(.orange)
                }
            }
            if let notes = device.spec.notes {
                Text(notes).font(.caption).foregroundStyle(.secondary)
            }
            if let source = device.spec.source, let url = URL(string: source) {
                Link("Quelle öffnen", destination: url).font(.caption)
            }
            if !device.spec.rearConnectors.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Anschlüsse hinten").font(.caption).foregroundStyle(.secondary)
                    ForEach(device.spec.rearConnectors, id: \.self) { connector in
                        Text("\(connector.count)× \(connector.type)" + (connector.label.map { " – \($0)" } ?? ""))
                            .font(.caption)
                    }
                }
            }
            TextField("Notizen", text: Binding(
                get: { device.notes ?? "" },
                set: { device.notes = $0.isEmpty ? nil : $0 }
            ), axis: .vertical)
            Button("Gerät entfernen", role: .destructive, action: onRemove)
        }
    }

    private var positionText: String {
        let units = device.units
        let range = units.count == 1 ? "HE \(units.lowerBound)" : "HE \(units.lowerBound)–\(units.upperBound)"
        guard device.spec.width != .full else { return range }
        let slots = device.spec.width.slotsPerUnit
        let names = slots == 2 ? ["links", "rechts"] : ["links", "Mitte", "rechts"]
        return "\(range), \(names[min(device.slot, slots - 1)])"
    }
}

private struct RackSection: View {
    @Binding var rack: Rack

    var body: some View {
        Section("Rack") {
            TextField("Name", text: $rack.name)
            Picker("Bauform", selection: $rack.kind) {
                ForEach(RackKind.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Stepper(value: $rack.heightUnits, in: 1...60) {
                LabeledContent("Höhe", value: "\(rack.heightUnits) HE")
            }
            TextField("Einbautiefe (mm)", value: $rack.depthMM, format: .number, prompt: Text("unbekannt"))
            TextField("Leergewicht Case (kg)", value: $rack.caseWeightKG, format: .number, prompt: Text("0"))
            TextField("Max. Zuladung (kg)", value: $rack.maxLoadKG, format: .number, prompt: Text("unbekannt"))
        }
        Section("Summen") {
            LabeledContent("Belegt vorne", value: "\(rack.usedUnits(on: .front)) von \(rack.heightUnits) HE")
            LabeledContent("Belegt hinten", value: "\(rack.usedUnits(on: .rear)) von \(rack.heightUnits) HE")
            LabeledContent("Geräte", value: Formatters.kg(rack.devicesWeightKG))
            LabeledContent("Gesamtgewicht", value: Formatters.kg(rack.totalWeightKG))
            LabeledContent("Leistung", value: "\(Formatters.watts(rack.totalPowerW)) · \(Formatters.amps(rack.totalCurrentA)) bei 230 V")
        }
    }
}

private struct WarningsSection: View {
    let rack: Rack

    var body: some View {
        let warnings = rack.warnings
        Section("Hinweise") {
            if warnings.isEmpty {
                Label("Keine Hinweise", systemImage: "checkmark.circle").foregroundStyle(.secondary)
            }
            ForEach(warnings) { warning in
                Label {
                    Text(warning.message).font(.caption)
                } icon: {
                    Image(systemName: icon(for: warning.severity))
                        .foregroundStyle(color(for: warning.severity))
                }
            }
        }
    }

    private func icon(for severity: RackWarning.Severity) -> String {
        switch severity {
        case .error: return "xmark.octagon.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .info: return "info.circle"
        }
    }

    private func color(for severity: RackWarning.Severity) -> Color {
        switch severity {
        case .error: return .red
        case .warning: return .orange
        case .info: return .secondary
        }
    }
}

private struct ProjectSection: View {
    @Binding var info: ProjectInfo

    var body: some View {
        Section("Projekt") {
            TextField("Name", text: $info.name)
            TextField("Veranstaltung", text: optional($info.event))
            TextField("Datum", text: optional($info.date), prompt: Text("JJJJ-MM-TT"))
            TextField("Erstellt von", text: optional($info.author))
        }
    }

    private func optional(_ binding: Binding<String?>) -> Binding<String> {
        Binding(get: { binding.wrappedValue ?? "" },
                set: { binding.wrappedValue = $0.isEmpty ? nil : $0 })
    }
}
