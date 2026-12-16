public import Foundation

/// Renders the generated package's `Package.swift` from a template.
///
/// The template contains marker lines that are replaced with one library
/// product and one target per module:
///
/// ```swift
/// products: [
///     // {{PRODUCTS}}
/// ],
/// targets: [
///     // {{TARGETS}}
/// ],
/// ```
public struct PackageManifest: Sendable {
    /// A module of the generated package.
    public struct Module: Sendable, Hashable {
        /// The module name, e.g. `AppStoreConnectKit_Apps`.
        public var name: String
        /// Modules this module imports.
        public var dependencies: [String]

        public init(name: String, dependencies: [String] = []) {
            self.name = name
            self.dependencies = dependencies
        }
    }

    /// The marker line replaced with the library products.
    public static let productsPlaceholder = "// {{PRODUCTS}}"
    /// The marker line replaced with the targets.
    public static let targetsPlaceholder = "// {{TARGETS}}"
    /// The umbrella module that re-exports every module.
    public static let umbrellaModuleName = AppStoreConnectKitInterface.moduleName

    /// The manifest template.
    public var template: String
    /// The modules of the generated package.
    public var modules: [Module]

    public init(template: String, modules: [Module]) {
        self.template = template
        self.modules = modules
    }

    /// The modules ordered as they are rendered: core first, then by name.
    public var orderedModules: [Module] {
        modules.sorted { lhs, rhs in
            let left = lhs.name == GeneratedModule.appStoreConnectKitCore.name
            let right = rhs.name == GeneratedModule.appStoreConnectKitCore.name
            if left != right {
                return left
            }
            return lhs.name < rhs.name
        }
    }

    /// The manifest with the placeholder lines expanded.
    public func render() -> String {
        let umbrella = Module(name: Self.umbrellaModuleName)
        let products = [product(for: umbrella)] + orderedModules.map(product(for:))
        let targets =
            [
                target(for: Module(name: umbrella.name, dependencies: orderedModules.map(\.name)))
            ] + orderedModules.map(target(for:))
        return
            template
            .components(separatedBy: "\n")
            .flatMap { line -> [String] in
                let indent = String(line.prefix(while: { $0 == " " }))
                switch line.trimmingCharacters(in: .whitespaces) {
                case Self.productsPlaceholder:
                    return Self.indented(products, by: indent)
                case Self.targetsPlaceholder:
                    return Self.indented(targets, by: indent)
                default:
                    return [line]
                }
            }
            .joined(separator: "\n")
    }

    /// Writes the rendered manifest to `<outputPath>/Package.swift`.
    ///
    /// - Parameter outputPath: The root of the generated package.
    /// - Returns: The URL of the written file.
    @discardableResult
    public func write(to outputPath: URL) throws -> URL {
        let url = outputPath.appending(path: "Package.swift")
        try render().write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func indented(_ sources: [String], by indent: String) -> [String] {
        sources.flatMap { source in
            source.components(separatedBy: "\n").map { indent + $0 }
        }
    }

    private func product(for module: Module) -> String {
        """
        .library(
            name: "\(module.name)",
            targets: ["\(module.name)"]
        ),
        """
    }

    private func target(for module: Module) -> String {
        guard !module.dependencies.isEmpty else {
            return """
                .target(
                    name: "\(module.name)"
                ),
                """
        }
        let dependencies = module.dependencies
            .map { "        \"\($0)\"," }
            .joined(separator: "\n")
        return """
            .target(
                name: "\(module.name)",
                dependencies: [
            \(dependencies)
                ]
            ),
            """
    }
}
