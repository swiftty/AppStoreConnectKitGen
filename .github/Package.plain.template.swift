// swift-tools-version: 6.4
import PackageDescription

// A plain manifest for build-testing the generated sources in this repository.
// The bundled Package.template.swift declares the deployment repository's test
// targets and AppStoreConnectToken target, whose sources do not exist here.
let package = Package(
    name: "AppStoreConnectKit",
    platforms: [
        .macOS(.v12), .iOS(.v16), .tvOS(.v16), .visionOS(.v26)
    ],
    products: [
        // {{PRODUCTS}}
    ],
    targets: [
        // {{TARGETS}}
    ]
)
