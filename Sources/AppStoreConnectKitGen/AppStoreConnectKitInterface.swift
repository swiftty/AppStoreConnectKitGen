public import Foundation
import SwiftSyntax
import SwiftSyntaxBuilder

/// The umbrella module that re-exports every generated module.
///
/// `import AppStoreConnectKit` gives clients access to all types of the
/// generated package through a single import.
public struct AppStoreConnectKitInterface: Sendable {
    /// The name of the umbrella module.
    public static let moduleName = "AppStoreConnectKit"
    /// The file name used when writing the umbrella module.
    public static let fileName = "AppStoreConnectKit.swift"

    /// The modules re-exported by the umbrella module.
    public var modules: [GeneratedModule]

    public init(modules: [GeneratedModule]) {
        self.modules = modules
    }

    /// The module the file is written into.
    public var module: GeneratedModule {
        GeneratedModule(Self.moduleName)
    }

    /// The modules in render order, de-duplicated with Core first.
    public var orderedModules: [GeneratedModule] {
        var seen: Set<String> = []
        let unique = modules.filter { seen.insert($0.name).inserted }
        return unique.sorted { lhs, rhs in
            let left = lhs == .appStoreConnectKitCore
            let right = rhs == .appStoreConnectKitCore
            if left != right {
                return left
            }
            return lhs.name < rhs.name
        }
    }

    /// Builds the source file with one re-export per module.
    public func makeSourceFile() -> SwiftSourceFile {
        SwiftSourceFile(
            syntax: SourceFileSyntax {
                for module in orderedModules {
                    ImportDeclSyntax(
                        attributes: AttributeListSyntax {
                            AttributeSyntax("@_exported")
                        },
                        path: ImportPathComponentListSyntax {
                            ImportPathComponentSyntax(name: .identifier(module.name))
                        },
                    )
                }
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
