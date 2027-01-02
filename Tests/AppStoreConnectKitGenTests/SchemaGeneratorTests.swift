import Forma
import FormaJSON
import Foundation
import OpenAPISchema
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct SchemaGeneratorTests {
    @Test
    func writesSchemasIntoAssignedModules() throws {
        let output = try makeOutputDirectory()
        defer { try? FileManager.default.removeItem(at: output) }

        let document = SchemaFixture.document()
        let generator = SchemaGenerator(document: document, assignments: assignments(for: document))
        let urls = try generator.write(to: output)

        #expect(urls.count == 39)
        #expect(FileManager.default.fileExists(atPath: coreFile("Platform", in: output).path))
        #expect(FileManager.default.fileExists(atPath: appsFile("AccessibilityDeclaration", in: output).path))
        #expect(!FileManager.default.fileExists(atPath: output.appending(path: "Sources/Unclassified").path))
    }

    @Test
    func importsReferencedModules() throws {
        let output = try makeOutputDirectory()
        defer { try? FileManager.default.removeItem(at: output) }

        let document = SchemaFixture.document()
        let generator = SchemaGenerator(document: document, assignments: assignments(for: document))
        try generator.write(to: output)

        // AccessibilityDeclaration is in Apps and references ResourceLinks in Core.
        let declaration = try String(
            contentsOf: appsFile("AccessibilityDeclaration", in: output),
            encoding: .utf8,
        )
        #expect(declaration.contains("import AppStoreConnectKit_Core\n"))
        #expect(!declaration.contains("import AppStoreConnectKit_Apps\n"))

        // Platform references no other schema.
        let platform = try String(contentsOf: coreFile("Platform", in: output), encoding: .utf8)
        #expect(platform.hasPrefix("import Foundation\n\n"))
        #expect(!platform.contains("import AppStoreConnectKit_"))
    }

    @Test
    func importsCoreForLink() throws {
        let document = try FormaJSON::JSONDecoder().decode(
            OpenAPIDocument.self,
            from: Data(
                """
                {
                  "openapi": "3.0.1",
                  "info": { "title": "Links", "version": "1.0.0" },
                  "components": {
                    "schemas": {
                      "Resource": {
                        "type": "object",
                        "properties": {
                          "next": { "type": "string", "format": "uri-reference" }
                        }
                      }
                    }
                  }
                }
                """.utf8
            ),
        )
        let assignments = SchemaAssignments(schemas: [
            "Resource": SchemaAssignments.Assignment(module: "AppStoreConnectKit_Apps")
        ])

        let interface = try #require(
            try SchemaGenerator(document: document, assignments: assignments).interfaces().first
        )

        #expect(interface.imports.map(\.name) == ["AppStoreConnectKit_Core"])
        #expect(interface.render().contains("import AppStoreConnectKit_Core\n"))
        #expect(interface.render().contains("public var next: Link?"))
    }

    @Test
    func failsForMissingAssignment() {
        let document = SchemaFixture.document()
        var assignments = assignments(for: document)
        assignments.schemas.removeValue(forKey: "AccessibilityDeclaration")
        let generator = SchemaGenerator(document: document, assignments: assignments)

        #expect(throws: SchemaGenerationError.self) {
            try generator.interfaces()
        }
    }

    /// Assigns AccessibilityDeclaration and App to Apps, ErrorResponse to the
    /// literal Unclassified module and everything else to Core.
    private func assignments(for document: OpenAPIDocument) -> SchemaAssignments {
        var schemas: [String: SchemaAssignments.Assignment] = [:]
        for (name, _) in document.components?.schemas ?? [:] {
            let module =
                switch name {
                case "AccessibilityDeclaration", "App": "AppStoreConnectKit_Apps"
                case "ErrorResponse": "Unclassified"
                default: "AppStoreConnectKit_Core"
                }
            schemas[name] = SchemaAssignments.Assignment(module: module)
        }
        return SchemaAssignments(specVersion: "1.0.0", schemas: schemas)
    }

    private func makeOutputDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "SchemaGeneratorTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func coreFile(_ name: String, in output: URL) -> URL {
        output.appending(path: "Sources/AppStoreConnectKit_Core/Schemas/\(name).swift")
    }

    private func appsFile(_ name: String, in output: URL) -> URL {
        output.appending(path: "Sources/AppStoreConnectKit_Apps/Schemas/\(name).swift")
    }
}
