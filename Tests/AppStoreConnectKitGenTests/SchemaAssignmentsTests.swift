import Foundation
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct SchemaAssignmentsTests {
    @Test
    func readsAssignments() throws {
        let url = try write(
            """
            {
              "specVersion": "4.5.1",
              "paths": {},
              "schemas": {
                "App": {
                  "module": "AppStoreConnectKit_Apps",
                  "referencedBy": ["AppStoreConnectKit_Apps"],
                  "rule": "exclusive"
                },
                "Logo": { "module": "Unclassified" }
              }
            }
            """
        )
        defer { try? FileManager.default.removeItem(at: url) }

        let assignments = try SchemaAssignments.read(from: url)

        #expect(assignments.specVersion == "4.5.1")
        #expect(assignments.schemas.count == 2)
        #expect(assignments.assignment(for: "App")?.module == "AppStoreConnectKit_Apps")
        #expect(assignments.assignment(for: "App")?.referencedBy == ["AppStoreConnectKit_Apps"])
        #expect(assignments.assignment(for: "App")?.isUnclassified == false)
        #expect(assignments.assignment(for: "Logo")?.referencedBy == [])
        #expect(assignments.assignment(for: "Logo")?.rule == "exclusive")
        #expect(assignments.assignment(for: "Logo")?.isUnclassified == true)
        #expect(assignments.assignment(for: "Missing") == nil)
    }

    @Test
    func readsAssignmentsFromPath() throws {
        let url = try write(#"{ "schemas": { "App": { "module": "AppStoreConnectKit_Apps" } } }"#)
        defer { try? FileManager.default.removeItem(at: url) }

        let assignments = try SchemaAssignments.read(fromPath: url.path(percentEncoded: false))

        #expect(assignments.specVersion == nil)
        #expect(assignments.assignment(for: "App")?.module == "AppStoreConnectKit_Apps")
    }

    @Test
    func failsForMissingFile() {
        let url = FileManager.default.temporaryDirectory.appending(path: "missing-\(UUID().uuidString).json")

        #expect(throws: (any Error).self) {
            try SchemaAssignments.read(from: url)
        }
    }

    private func write(_ contents: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "assignment-\(UUID().uuidString).json")
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
