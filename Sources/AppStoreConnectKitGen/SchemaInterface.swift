public import Foundation
package import OpenAPISchema
import SwiftSyntax
import SwiftSyntaxBuilder

/// A Swift source file generated for one OpenAPI component schema.
///
/// Like ``RuntimeSources`` the file is written through
/// ``GeneratedModule``, so `SchemaInterface.write(to:)` places it at
/// `<output>/Sources/<module>/<schema>.swift` using the module assigned in
/// `assignment.json`.
public struct SchemaInterface: Sendable {
    /// The component schema name, used as the file and main type name.
    public let name: String
    /// The module the file is written into.
    public let module: GeneratedModule
    /// Modules imported by the file because its types reference them.
    public let imports: [GeneratedModule]
    /// The rendered declaration of the schema.
    public let sourceFile: SwiftSourceFile

    package init(
        name: String,
        schema: OpenAPIDocument.Schema,
        document: OpenAPIDocument,
        module: GeneratedModule,
        imports: [GeneratedModule] = [],
    ) {
        self.name = name
        self.module = module
        self.imports = imports
        self.sourceFile = SchemaSourceFileBuilder(
            name: name,
            document: document,
            imports: imports,
        ).makeSourceFile(for: schema)
    }

    /// The file name, e.g. `AccessibilityDeclaration.swift`.
    public var fileName: String {
        "\(name).swift"
    }

    /// Renders the file as Swift source text.
    public func render() -> String {
        sourceFile.render(using: GeneratedCodeFormat())
    }

    /// Writes the file to `<outputPath>/Sources/<module>/Schemas/<fileName>`.
    ///
    /// - Parameter outputPath: The root of the generated package.
    /// - Returns: The URL of the written file.
    @discardableResult
    public func write(to outputPath: URL) throws -> URL {
        let directory = module.sourcesDirectory(in: outputPath).appending(path: "Schemas")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: fileName)
        try render().write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

/// Generates ``SchemaInterface`` files for every component schema of a
/// document, using the module assignments from `assignment.json`.
public struct SchemaGenerator {
    package var document: OpenAPIDocument
    /// The schema module assignments, usually read with
    /// ``SchemaAssignments/read(from:)``.
    public var assignments: SchemaAssignments

    package init(document: OpenAPIDocument, assignments: SchemaAssignments) {
        self.document = document
        self.assignments = assignments
    }

    /// Creates the interface of every classified component schema, in
    /// document order.
    ///
    /// Schemas assigned to `Unclassified` are skipped: they are not reachable
    /// from any classified endpoint and may reference types across module
    /// boundaries. Each file imports the modules that the schema's types
    /// reference, transitively, so multi-module output stays self-describing.
    ///
    /// - Throws: ``SchemaGenerationError/missingAssignment(_:)`` when a schema
    ///   is not listed in `assignment.json`.
    public func interfaces() throws -> [SchemaInterface] {
        let schemas = SchemaReferences.index(of: document)
        var interfaces: [SchemaInterface] = []
        for (name, schema) in document.components?.schemas ?? [:] {
            guard let assignment = assignments.assignment(for: name) else {
                throw SchemaGenerationError.missingAssignment(name)
            }
            guard !assignment.isUnclassified else {
                continue
            }
            let module = GeneratedModule(assignment.module)
            let imports = referencedModules(of: schema, schemas: schemas)
                .subtracting([module.name])
                .sorted()
                .map(GeneratedModule.init)
            interfaces.append(
                SchemaInterface(
                    name: name,
                    schema: schema,
                    document: document,
                    module: module,
                    imports: imports,
                )
            )
        }
        return interfaces
    }

    /// Writes every schema interface into its assigned module.
    ///
    /// - Parameter outputPath: The root of the generated package.
    /// - Returns: The URLs of the written files.
    @discardableResult
    public func write(to outputPath: URL) throws -> [URL] {
        try interfaces().map { try $0.write(to: outputPath) }
    }

    /// The modules referenced by `schema`, directly or through another schema.
    private func referencedModules(
        of schema: OpenAPIDocument.Schema,
        schemas: [String: OpenAPIDocument.Schema],
    ) -> Set<String> {
        var modules: Set<String> = []
        var visited: Set<String> = []
        var pending: [OpenAPIDocument.Schema] = [schema]
        while let current = pending.popLast() {
            // `Link` is declared in the core module.
            if SchemaReferences.usesLink(in: current) {
                modules.insert(GeneratedModule.appStoreConnectKitCore.name)
            }
            for name in SchemaReferences.names(in: current) where visited.insert(name).inserted {
                if let module = assignments.schemas[name]?.module {
                    modules.insert(module)
                }
                if let referenced = schemas[name] {
                    pending.append(referenced)
                }
            }
        }
        return modules
    }
}

/// Errors raised while generating schema interfaces.
public enum SchemaGenerationError: Error, CustomStringConvertible {
    /// The schema is not listed in `assignment.json`.
    case missingAssignment(String)

    public var description: String {
        switch self {
        case .missingAssignment(let schema):
            "no module assignment for schema \(schema); run moduleclassifier to update assignment.json"
        }
    }
}

// MARK: - File contents

/// Builds the source file of a single component schema.
struct SchemaSourceFileBuilder {
    let name: String
    let document: OpenAPIDocument
    /// Modules imported by the file, in addition to Foundation.
    var imports: [GeneratedModule] = []

    func makeSourceFile(for schema: OpenAPIDocument.Schema) -> SwiftSourceFile {
        let mapping = SchemaMapper(document: document).map(schema, named: name, isRoot: true)
        var declarations: [DeclSyntax] = []

        if let declaration = mapping.declaration {
            declarations.append(declaration)
            if mapping.declarationName != name {
                let alias = typealiasDeclaration(
                    type: mapping.type,
                    documentation: schema.description,
                )
                declarations.append(
                    alias.with(\.leadingTrivia, .newlines(2) + alias.leadingTrivia)
                )
            }
        } else if mapping.type != .reference(name) {
            declarations.append(
                typealiasDeclaration(type: mapping.type, documentation: schema.description)
            )
        }
        if let root = mapping.declarationName {
            declarations.append(contentsOf: extensionDeclarations(for: mapping.nested, under: root))
        }

        if let first = declarations.first {
            declarations[0] = first.with(\.leadingTrivia, .newlines(2) + first.leadingTrivia)
        }

        return SwiftSourceFile(
            syntax: SourceFileSyntax {
                FoundationImports.foundation
                for module in imports {
                    importDeclaration(module)
                }
                for declaration in declarations {
                    declaration
                }
            }
        )
    }

    private func importDeclaration(_ module: GeneratedModule) -> ImportDeclSyntax {
        ImportDeclSyntax(
            path: ImportPathComponentListSyntax {
                ImportPathComponentSyntax(name: .identifier(module.name))
            }
        )
    }

    private func typealiasDeclaration(type: SwiftType, documentation: String?) -> DeclSyntax {
        var declaration = DeclSyntax(
            TypeAliasDeclSyntax(
                modifiers: [.publicModifier],
                name: .identifier(SwiftName.escaped(name)),
                initializer: TypeInitializerClauseSyntax(value: type.syntax),
            )
        )
        declaration = declaration.with(
            \.leadingTrivia,
            documentationTrivia(documentation) + declaration.leadingTrivia,
        )
        return declaration
    }
}

// MARK: - Extensions

/// Groups nested declarations by the type they extend and wraps each group in
/// an extension.
///
/// `State` nested in `Attributes` nested in `App` becomes
/// `extension App { struct Attributes }` followed by
/// `extension App.Attributes { struct State }`.
func extensionDeclarations(for nested: [NestedDeclaration], under root: String) -> [DeclSyntax] {
    var groups: [(target: [String], members: [DeclSyntax])] = []
    for entry in nested {
        let target = Array(entry.path.dropLast())
        if let index = groups.firstIndex(where: { $0.target == target }) {
            groups[index].members.append(entry.declaration)
        } else {
            groups.append((target: target, members: [entry.declaration]))
        }
    }

    return groups.map { group in
        let typeName = ([root] + group.target).joined(separator: ".")
        let declaration = DeclSyntax(
            ExtensionDeclSyntax(
                extendedType: TypeSyntax(stringLiteral: typeName),
                memberBlockBuilder: {
                    for member in spacedDeclarations(group.members) {
                        member
                    }
                },
            )
        )
        return declaration.with(\.leadingTrivia, .newlines(2) + declaration.leadingTrivia)
    }
}

// MARK: - References

/// Collects the component schema names a schema refers to.
enum SchemaReferences {
    /// The component schemas of `document`, indexed by name.
    static func index(of document: OpenAPIDocument) -> [String: OpenAPIDocument.Schema] {
        var schemas: [String: OpenAPIDocument.Schema] = [:]
        for (name, schema) in document.components?.schemas ?? [:] {
            schemas[name] = schema
        }
        return schemas
    }

    /// The names referenced by `schema` at any depth.
    static func names(in schema: OpenAPIDocument.Schema) -> Set<String> {
        var names: Set<String> = []
        _ = collect(from: schema, into: &names)
        return names
    }

    /// Whether `schema` contains a `uri-reference` string, which maps to
    /// `Link` in the core module.
    static func usesLink(in schema: OpenAPIDocument.Schema) -> Bool {
        var names: Set<String> = []
        return collect(from: schema, into: &names)
    }

    /// Collects the referenced names and reports whether a `Link` is used.
    @discardableResult
    private static func collect(from schema: OpenAPIDocument.Schema, into names: inout Set<String>) -> Bool {
        var usesLink = schema.format == "uri-reference"
        if let reference = schema.ref, let name = SchemaMapper.schemaName(from: reference) {
            names.insert(name)
        }
        for (_, property) in schema.properties ?? [:] {
            usesLink = collect(from: property, into: &names) || usesLink
        }
        if let items = schema.items {
            usesLink = collect(from: items, into: &names) || usesLink
        }
        if let additionalProperties = schema.additionalProperties {
            usesLink = collect(from: additionalProperties, into: &names) || usesLink
        }
        if let not = schema.not {
            usesLink = collect(from: not, into: &names) || usesLink
        }
        for composed in (schema.allOf ?? []) + (schema.oneOf ?? []) + (schema.anyOf ?? []) {
            usesLink = collect(from: composed, into: &names) || usesLink
        }
        return usesLink
    }
}
