import Foundation
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct AppStoreConnectKitInterfaceTests {
    @Test
    func rendersReExportsWithCoreFirst() {
        let interface = AppStoreConnectKitInterface(modules: [
            GeneratedModule("AppStoreConnectKit_Apps"),
            GeneratedModule("AppStoreConnectKit_Core"),
            GeneratedModule("AppStoreConnectKit_Apps"),
        ])

        #expect(
            interface.orderedModules.map(\.name) == [
                "AppStoreConnectKit_Core",
                "AppStoreConnectKit_Apps",
            ]
        )
        #expect(
            interface.render() == """
                @_exported import AppStoreConnectKit_Core
                @_exported import AppStoreConnectKit_Apps

                """
        )
    }

    @Test
    func writesUmbrellaModule() throws {
        let output = FileManager.default.temporaryDirectory
            .appending(path: "AppStoreConnectKitInterfaceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: output) }

        let interface = AppStoreConnectKitInterface(modules: [.appStoreConnectKitCore])
        let url = try interface.write(to: output)

        #expect(
            url
                == output
                .appending(path: "Sources")
                .appending(path: "AppStoreConnectKit")
                .appending(path: "AppStoreConnectKit.swift")
        )
        #expect(try String(contentsOf: url, encoding: .utf8) == "@_exported import AppStoreConnectKit_Core\n")
    }
}
