import Foundation
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct APIVersionInterfaceTests {
    @Test
    func rendersVersionConstant() {
        let source = APIVersionInterface(version: "4.6.1").render()

        #expect(source.contains("public let API_VERSION = \"4.6.1\""))
        #expect(!source.contains("enum"))
    }

    @Test
    func escapesVersion() {
        let source = APIVersionInterface(version: "1.0 \"beta\"").render()

        #expect(source.contains("public let API_VERSION = #\"1.0 \"beta\"\"#"))
    }

    @Test
    func writesVersionInterfaceToCoreModule() throws {
        let output = FileManager.default.temporaryDirectory
            .appending(path: "APIVersionInterfaceTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: output) }

        let url = try APIVersionInterface(version: "4.6.1").write(to: output)

        #expect(
            url
                == output
                .appending(path: "Sources")
                .appending(path: "AppStoreConnectKit_Core")
                .appending(path: "APIVersion.swift")
        )
        let source = try String(contentsOf: url, encoding: .utf8)
        #expect(source.hasPrefix("import Foundation\n"))
    }
}
