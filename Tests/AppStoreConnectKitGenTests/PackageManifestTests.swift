import Foundation
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct PackageManifestTests {
    @Test
    func rendersProductsAndTargets() {
        let manifest = PackageManifest(
            template: Self.template,
            modules: [
                .init(name: "AppStoreConnectKit_Apps", dependencies: ["AppStoreConnectKit_Core"]),
                .init(name: "AppStoreConnectKit_Core"),
            ],
        )

        #expect(manifest.render() == Self.expected)
    }

    @Test
    func ordersCoreFirst() {
        let manifest = PackageManifest(
            template: Self.template,
            modules: [
                .init(name: "AppStoreConnectKit_Webhooks"),
                .init(name: "AppStoreConnectKit_Core"),
                .init(name: "AppStoreConnectKit_Apps"),
            ],
        )

        #expect(
            manifest.orderedModules.map(\.name) == [
                "AppStoreConnectKit_Core",
                "AppStoreConnectKit_Apps",
                "AppStoreConnectKit_Webhooks",
            ]
        )
    }

    @Test
    func keepsTemplateWithoutPlaceholders() {
        let template = "// nothing to expand\n"
        let manifest = PackageManifest(template: template, modules: [.init(name: "AppStoreConnectKit_Core")])

        #expect(manifest.render() == template)
    }

    @Test
    func writesPackageSwift() throws {
        let output = FileManager.default.temporaryDirectory
            .appending(path: "PackageManifestTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: output) }

        let manifest = PackageManifest(
            template: Self.template,
            modules: [
                .init(name: "AppStoreConnectKit_Apps", dependencies: ["AppStoreConnectKit_Core"]),
                .init(name: "AppStoreConnectKit_Core"),
            ],
        )
        let url = try manifest.write(to: output)

        #expect(url == output.appending(path: "Package.swift"))
        #expect(try String(contentsOf: url, encoding: .utf8) == Self.expected)
    }

    private static let template = """
        // swift-tools-version: 6.4
        import PackageDescription

        let package = Package(
            name: "Test",
            products: [
                // {{PRODUCTS}}
            ],
            targets: [
                // {{TARGETS}}
            ]
        )

        """

    private static let expected = """
        // swift-tools-version: 6.4
        import PackageDescription

        let package = Package(
            name: "Test",
            products: [
                .library(
                    name: "AppStoreConnectKit",
                    targets: ["AppStoreConnectKit"]
                ),
                .library(
                    name: "AppStoreConnectKit_Core",
                    targets: ["AppStoreConnectKit_Core"]
                ),
                .library(
                    name: "AppStoreConnectKit_Apps",
                    targets: ["AppStoreConnectKit_Apps"]
                ),
            ],
            targets: [
                .target(
                    name: "AppStoreConnectKit",
                    dependencies: [
                        "AppStoreConnectKit_Core",
                        "AppStoreConnectKit_Apps",
                    ]
                ),
                .target(
                    name: "AppStoreConnectKit_Core"
                ),
                .target(
                    name: "AppStoreConnectKit_Apps",
                    dependencies: [
                        "AppStoreConnectKit_Core",
                    ]
                ),
            ]
        )

        """
}
