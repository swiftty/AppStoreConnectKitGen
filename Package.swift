// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AppStoreConnectKitGen",
    platforms: [
        .macOS(.v27)
    ],
    products: [
        .library(
            name: "AppStoreConnectKitGen",
            targets: ["AppStoreConnectKitGen"],
        ),

        .executable(
            name: "moduleclassifier",
            targets: ["moduleclassifier"],
        ),

        .executable(
            name: "asckitgen",
            targets: ["asckitgen"],
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftty/Forma", from: "0.3.0"),
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.8.2"),
        .package(url: "https://github.com/swiftlang/swift-syntax", from: "604.0.0"),

        // .package(url: "https://github.com/swiftty/swift-project-starter", from: "0.3.0"),
        // AUTO GENERATED ↓: swift-project-starter: deps
        .package(url: "https://github.com/swiftty/swift-format-plugin", from: "1.0.0"),
        // AUTO GENERATED ↑: swift-project-starter: deps
    ],
    targets: [
        .target(
            name: "AppStoreConnectKitGen",
            dependencies: [
                "OpenAPISchema",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftBasicFormat", package: "swift-syntax"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency")
            ],
        ),
        .testTarget(
            name: "AppStoreConnectKitGenTests",
            dependencies: [
                "AppStoreConnectKitGen",
                "OpenAPISchema",
                .product(name: "Forma", package: "Forma"),
                .product(name: "FormaJSON", package: "Forma"),
            ],
            resources: [
                .copy("Fixtures")
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency")
            ],
        ),

        .target(
            name: "OpenAPISchema",
            dependencies: [
                .product(name: "Forma", package: "Forma")
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency")
            ],
        ),
        .testTarget(
            name: "OpenAPISchemaTests",
            dependencies: [
                "OpenAPISchema",
                .product(name: "Forma", package: "Forma"),
                .product(name: "FormaJSON", package: "Forma"),
            ],
            resources: [
                .copy("Fixtures")
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency")
            ],
        ),
    ],
)

package.targets += [
    .executableTarget(
        name: "moduleclassifier",
        dependencies: [
            "OpenAPISchema",
            .product(name: "Forma", package: "Forma"),
            .product(name: "FormaJSON", package: "Forma"),
            .product(name: "ArgumentParser", package: "swift-argument-parser"),
        ],
        path: "Sources/_exec/moduleclassifier",
    ),
    .executableTarget(
        name: "asckitgen",
        dependencies: [
            "AppStoreConnectKitGen",
            "OpenAPISchema",
            .product(name: "Forma", package: "Forma"),
            .product(name: "FormaJSON", package: "Forma"),
            .product(name: "ArgumentParser", package: "swift-argument-parser"),
        ],
        path: "Sources/_exec/asckitgen",
        resources: [
            .copy("Resources")
        ],
    ),
]

// AUTO GENERATED ↓: swift-project-starter: settings
for target in package.targets {
    if [.executable, .test, .regular].contains(target.type) {
        target.swiftSettings =
            (target.swiftSettings ?? []) + [
                .enableUpcomingFeature("InternalImportsByDefault"),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("MemberImportVisibility"),
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableUpcomingFeature("ImmutableWeakCaptures"),
                .enableUpcomingFeature("ExistentialAny"),
            ]
        target.plugins =
            (target.plugins ?? []) + [
                .plugin(name: "Lint", package: "swift-format-plugin")
            ]
    }
}
// AUTO GENERATED ↑: swift-project-starter: settings
