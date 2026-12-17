public import Foundation
import SwiftSyntax
import SwiftSyntaxBuilder

/// The App Store Connect API version that the generated sources were generated from.
///
/// The version is read from `info.version` of the OpenAPI document and written
/// as a Swift global constant into the core module, so every module of the
/// generated package can report the API version its types belong to.
public struct APIVersionInterface: Sendable {
    /// The file name used when writing the interface to a module.
    public static let fileName = "APIVersion.swift"

    /// The App Store Connect API version, e.g. `4.6.1`.
    public var version: String

    /// The module the file is written into.
    public var module: GeneratedModule

    public init(
        version: String,
        module: GeneratedModule = .appStoreConnectKitCore,
    ) {
        self.version = version
        self.module = module
    }

    /// Builds the source file with the version constant.
    public func makeSourceFile() -> SwiftSourceFile {
        SwiftSourceFile(
            syntax: SourceFileSyntax {
                FoundationImports.foundation
                let declaration = declaration
                declaration.with(\.leadingTrivia, .newlines(2) + declaration.leadingTrivia)
            }
        )
    }

    /// Renders the file as Swift source text.
    public func render() -> String {
        makeSourceFile().render(using: GeneratedCodeFormat())
    }

    /// Writes the file to `<outputPath>/Sources/<module>/<fileName>`.
    ///
    /// - Parameter outputPath: The root of the generated package.
    /// - Returns: The URL of the written file.
    @discardableResult
    public func write(to outputPath: URL) throws -> URL {
        let directory = module.sourcesDirectory(in: outputPath)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: Self.fileName)
        try render().write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

// MARK: - Declarations

extension APIVersionInterface {
    /// The declaration of the version constant.
    var declaration: DeclSyntax {
        DeclSyntax(
            """
            /// The version of the App Store Connect API the generated sources target.
            public let API_VERSION = \(literal: version)
            """
        )
    }
}
