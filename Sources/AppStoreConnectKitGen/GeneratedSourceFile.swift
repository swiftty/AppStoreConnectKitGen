public import Foundation

/// A module that generated source files are written into.
///
/// Modules are identified by their name only; the directory layout is derived
/// from the base output path when a file is written.
public struct GeneratedModule: Sendable, Hashable {
    /// The module name as it appears in the package manifest and on disk.
    public var name: String

    public init(_ name: String) {
        self.name = name
    }

    /// The core module of AppStoreConnectKit.
    public static let appStoreConnectKitCore = GeneratedModule("AppStoreConnectKit_Core")

    /// The module of the fixed runtime support sources.
    public static let appStoreConnectKitRuntime = GeneratedModule("AppStoreConnectKitRuntime")
}

extension GeneratedModule {
    /// The module's source directory: `<outputPath>/Sources/<module>`.
    public func sourcesDirectory(in outputPath: URL) -> URL {
        outputPath
            .appending(path: "Sources")
            .appending(path: name)
    }

    /// The location of a file in the module: `<outputPath>/Sources/<module>/<fileName>`.
    public func fileURL(named fileName: String, in outputPath: URL) -> URL {
        sourcesDirectory(in: outputPath).appending(path: fileName)
    }
}

/// A source file that the generator can render and write into a module.
public protocol GeneratedSourceFile: Sendable {
    /// The file name, including its extension.
    static var fileName: String { get }

    /// The module the file is written into by default.
    static var module: GeneratedModule { get }

    /// Builds the file's syntax tree.
    static func makeSourceFile() -> SwiftSourceFile

    /// Renders the file as Swift source text.
    static func render() -> String
}

extension GeneratedSourceFile {
    /// Renders the file using the generator's formatter.
    public static func render() -> String {
        makeSourceFile().render(using: GeneratedCodeFormat())
    }

    /// Writes the file to `<outputPath>/Sources/<module>/<fileName>`.
    ///
    /// - Parameter outputPath: The root of the generated package.
    /// - Returns: The URL of the written file.
    @discardableResult
    public static func write(to outputPath: URL) throws -> URL {
        try write(to: outputPath, in: module)
    }

    /// Writes the file to `<outputPath>/Sources/<module>/<fileName>`.
    ///
    /// - Parameters:
    ///   - outputPath: The root of the generated package.
    ///   - module: The module to write the file into, overriding ``module``.
    /// - Returns: The URL of the written file.
    @discardableResult
    public static func write(to outputPath: URL, in module: GeneratedModule) throws -> URL {
        let directory = module.sourcesDirectory(in: outputPath)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: fileName)
        try render().write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
