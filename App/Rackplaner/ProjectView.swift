import SwiftUI
import UniformTypeIdentifiers
import RackplanerKit

/// Hauptfenster eines Projekts: Bibliothek links, Racks in der Mitte, Eigenschaften rechts.
struct ProjectView: View {
    @Binding var document: RackplanDocument
    @State private var selectedRackID: Rack.ID?
    @State private var selectedDeviceID: MountedDevice.ID?
    @State private var insertSide: RackSide = .front
    @State private var message: String?
    @State private var showsInspector = true
    @State private var exportedPDF: PDFFile?
    @State private var showsExporter = false

    var body: some View {
        NavigationSplitView {
            LibraryView(onAdd: add)
                .navigationSplitViewColumnWidth(min: 260, ideal: 300)
        } detail: {
            ScrollView([.horizontal, .vertical]) {
                HStack(alignment: .top, spacing: 40) {
                    ForEach($document.project.racks) { $rack in
                        RackColumn(
                            rack: $rack,
                            isSelected: rack.id == currentRackID,
                            selectedDeviceID: selectedDeviceID,
                            actions: actions
                        )
                        .onTapGesture {
                            selectedRackID = rack.id
                            selectedDeviceID = nil
                        }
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
                        .onTapGesture { self.message = nil }
                }
            }
            .overlay {
                if document.project.racks.isEmpty {
                    ContentUnavailableView("Noch kein Rack", systemImage: "rectangle.stack",
                                           description: Text("Lege mit „Rack hinzufügen“ ein Rack an."))
                }
            }
        }
        .navigationTitle(document.project.info.name)
        .inspector(isPresented: $showsInspector) {
            InspectorView(
                project: $document.project,
                rackID: currentRackID,
                deviceID: selectedDeviceID,
                onRemoveDevice: removeDevice,
                onRemoveRack: removeRack
            )
            .inspectorColumnWidth(min: 260, ideal: 300, max: 400)
        }
        .toolbar {
            ToolbarItem {
                Picker("Einbauseite für +", selection: $insertSide) {
                    ForEach(RackSide.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                .help("Seite, auf der Geräte mit + eingebaut werden")
            }
            ToolbarItem {
                Button("Rack hinzufügen", systemImage: "plus.rectangle.on.rectangle", action: addRack)
            }
            ToolbarItem {
                Button("Gerät entfernen", systemImage: "trash") {
                    if let selectedDeviceID { removeDevice(selectedDeviceID) }
                }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(selectedDeviceID == nil)
            }
            ToolbarItem {
                Button("PDF exportieren", systemImage: "arrow.down.doc", action: exportPDF)
                    .disabled(document.project.racks.isEmpty)
            }
            ToolbarItem {
                Button("Eigenschaften", systemImage: "sidebar.right") { showsInspector.toggle() }
            }
        }
        .fileExporter(isPresented: $showsExporter, document: exportedPDF, contentType: .pdf,
                      defaultFilename: "\(document.project.info.name).pdf") { result in
            if case let .failure(error) = result {
                message = "PDF konnte nicht gespeichert werden: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Auswahl

    private var currentRackID: Rack.ID? {
        if let selectedRackID, document.project.racks.contains(where: { $0.id == selectedRackID }) {
            return selectedRackID
        }
        return document.project.racks.first?.id
    }

    private func rackIndex(_ id: Rack.ID?) -> Int? {
        document.project.racks.firstIndex { $0.id == id }
    }

    private func rackIndex(containing deviceID: MountedDevice.ID) -> Int? {
        document.project.racks.firstIndex { $0.device(withID: deviceID) != nil }
    }

    private var actions: RackViewActions {
        RackViewActions(
            select: { deviceID in
                selectedDeviceID = deviceID
                if let index = rackIndex(containing: deviceID) {
                    selectedRackID = document.project.racks[index].id
                }
            },
            drop: handleDrop,
            remove: removeDevice,
            flip: flipDevice
        )
    }

    // MARK: - Bearbeiten

    private func addRack() {
        let rack = Rack(name: "Rack \(document.project.racks.count + 1)", heightUnits: 12)
        document.project.racks.append(rack)
        selectedRackID = rack.id
        selectedDeviceID = nil
    }

    private func removeRack(_ id: Rack.ID) {
        document.project.racks.removeAll { $0.id == id }
        selectedRackID = document.project.racks.first?.id
        selectedDeviceID = nil
    }

    /// Fügt ein Gerät an der obersten freien Stelle des ausgewählten Racks ein.
    private func add(_ spec: DeviceSpec) {
        guard let index = rackIndex(currentRackID) else {
            message = "Bitte zuerst ein Rack anlegen."
            return
        }
        guard let device = document.project.racks[index].insertAtFirstFreeSpot(spec, side: insertSide) else {
            message = "Kein Platz mehr in \(document.project.racks[index].name) für \(spec.displayName)."
            return
        }
        selectedDeviceID = device.id
        message = nil
    }

    private func removeDevice(_ id: MountedDevice.ID) {
        guard let index = rackIndex(containing: id) else { return }
        document.project.racks[index].remove(id)
        if selectedDeviceID == id { selectedDeviceID = nil }
    }

    /// Setzt ein Gerät auf die andere Seite, an dieselbe Stelle oder die nächste freie.
    private func flipDevice(_ id: MountedDevice.ID) {
        guard let index = rackIndex(containing: id),
              let device = document.project.racks[index].device(withID: id) else { return }
        let side = device.side.opposite
        var rack = document.project.racks[index]
        if rack.move(id, to: device.position, side: side, slot: device.slot) {
            document.project.racks[index] = rack
            return
        }
        let removed = rack.remove(id)!
        if let spot = rack.firstFreeSpot(for: device.spec, side: side), rack.adopt(removed, at: spot.position, side: side, slot: spot.slot) {
            document.project.racks[index] = rack
        } else {
            message = "Auf der \(side.displayName) ist kein Platz für \(device.displayName)."
        }
    }

    /// Legt ein Gerät aus der Bibliothek oder einem Rack an der Stelle unter dem Mauszeiger ab.
    /// Die Oberkante des Geräts landet auf der Höheneinheit unter dem Zeiger.
    private func handleDrop(_ payload: DragPayload, at target: DropTarget) -> Bool {
        guard let targetIndex = rackIndex(target.rackID) else { return false }
        let targetRack = document.project.racks[targetIndex]

        func spot(for spec: DeviceSpec) -> (position: Int, slot: Int) {
            let height = max(spec.heightUnits, 1)
            let position = min(max(target.unit - height + 1, 1), max(targetRack.heightUnits - height + 1, 1))
            let slots = spec.width.slotsPerUnit
            let slot = min(Int(target.fraction * Double(slots)), slots - 1)
            return (position, slot)
        }

        switch payload {
        case let .library(specID):
            guard let spec = AppLibrary.shared.device(withID: specID) else { return false }
            let place = spot(for: spec)
            guard let device = document.project.racks[targetIndex].insert(spec, at: place.position, side: target.side, slot: place.slot) else {
                message = "An dieser Stelle ist kein Platz für \(spec.displayName)."
                return false
            }
            selectedRackID = target.rackID
            selectedDeviceID = device.id
            message = nil
            return true

        case let .mounted(sourceRackID, deviceID, sourceViewSide):
            guard let sourceIndex = rackIndex(sourceRackID),
                  let device = document.project.racks[sourceIndex].device(withID: deviceID) else { return false }
            // Innerhalb derselben Ansicht bleibt die Einbauseite; zieht man in die
            // andere Ansicht, wird das Gerät auf diese Seite gesetzt.
            let side = (sourceRackID == target.rackID && sourceViewSide == target.side) ? device.side : target.side
            let place = spot(for: device.spec)

            if sourceIndex == targetIndex {
                guard document.project.racks[targetIndex].move(deviceID, to: place.position, side: side, slot: place.slot) else {
                    message = "An dieser Stelle ist kein Platz für \(device.displayName)."
                    return false
                }
            } else {
                guard targetRack.canPlace(device.spec, at: place.position, side: side, slot: place.slot) else {
                    message = "An dieser Stelle ist kein Platz für \(device.displayName)."
                    return false
                }
                let removed = document.project.racks[sourceIndex].remove(deviceID)!
                document.project.racks[targetIndex].adopt(removed, at: place.position, side: side, slot: place.slot)
            }
            selectedRackID = target.rackID
            selectedDeviceID = deviceID
            message = nil
            return true
        }
    }

    // MARK: - PDF

    private func exportPDF() {
        do {
            exportedPDF = PDFFile(data: try PDFExporter.makePDF(for: document.project))
            showsExporter = true
        } catch {
            message = "PDF konnte nicht erstellt werden: \(error.localizedDescription)"
        }
    }
}

/// Ein Rack mit Kopfzeile, Summen sowie Vorder- und Rückansicht nebeneinander.
private struct RackColumn: View {
    @Binding var rack: Rack
    let isSelected: Bool
    let selectedDeviceID: UUID?
    let actions: RackViewActions

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Name", text: $rack.name)
                .textFieldStyle(.plain)
                .font(.headline)
            RackSummaryLine(rack: rack)
            HStack(alignment: .top, spacing: 24) {
                RackView(rack: rack, side: .front, selectedDeviceID: selectedDeviceID, actions: actions)
                RackView(rack: rack, side: .rear, selectedDeviceID: selectedDeviceID, actions: actions)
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

/// Kurzfassung: Höhe, Belegung, Gewicht, Strom und ein Warnsymbol.
struct RackSummaryLine: View {
    let rack: Rack

    var body: some View {
        let warnings = rack.warnings
        let worst = warnings.map(\.severity).max()
        HStack(spacing: 6) {
            Text(summary)
            if let worst, worst > .info {
                Label("\(warnings.filter { $0.severity > .info }.count)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(worst == .error ? Color.red : Color.orange)
                    .help(warnings.filter { $0.severity > .info }.map(\.message).joined(separator: "\n"))
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var summary: String {
        [
            "\(rack.heightUnits) HE \(rack.kind.displayName)",
            "vorne \(rack.usedUnits(on: .front)) / hinten \(rack.usedUnits(on: .rear)) HE belegt",
            Formatters.kg(rack.totalWeightKG),
            "\(Formatters.watts(rack.totalPowerW)) (\(Formatters.amps(rack.totalCurrentA)))",
        ].joined(separator: " · ")
    }
}

/// PDF-Daten für den Export-Dialog.
struct PDFFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
