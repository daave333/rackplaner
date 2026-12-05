import SwiftUI
import UniformTypeIdentifiers
import RackplanerKit

extension UTType {
    /// Muss zu UTExportedTypeDeclarations in project.yml passen.
    static let rackplan = UTType(exportedAs: "de.rackplaner.rackplan")
}

struct RackplanDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.rackplan] }

    var project: Project

    init(project: Project = .newProject()) {
        self.project = project
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        project = try ProjectCoder.decode(data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try ProjectCoder.encode(project))
    }
}
