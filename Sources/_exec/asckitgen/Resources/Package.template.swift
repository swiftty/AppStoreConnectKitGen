// swift-tools-version: 6.4
import PackageDescription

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

package.products += [
    .library(
        name: "AppStoreConnectToken",
        targets: ["AppStoreConnectToken"],
    )
]

var dependencies: [Package.Dependency] = []
var cryptoProducts: [Target.Dependency] = []

#if canImport(CryptoKit)
#else
dependencies = [
    .package(name: "swift-crypto", url: "https://github.com/apple/swift-crypto.git", from: "5.3.0")
]
cryptoProducts = [
    .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux, .windows]))
]
#endif

package.dependencies += dependencies

package.targets += [
    .testTarget(
        name: "AppStoreConnectKitTests",
        dependencies: ["AppStoreConnectKit"],
    ),
    .target(
        name: "AppStoreConnectToken",
        dependencies: cryptoProducts,
    ),
    .testTarget(
        name: "AppStoreConnectTokenTests",
        dependencies: ["AppStoreConnectToken"],
    )
]
