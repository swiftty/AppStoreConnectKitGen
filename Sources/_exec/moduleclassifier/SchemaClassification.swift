import Forma
import OpenAPISchema

/// Assigns component schemas to modules using the modules that reference them.
///
/// Schema references are followed transitively: a path that needs a response
/// schema also needs every schema that response schema refers to. A schema stays
/// in a feature module only when that module is its sole consumer; schemas needed
/// by several modules are shared through `AppStoreConnectKit_Core` so feature
/// modules never have to depend on each other.
enum SchemaClassification {
    /// The module that owns schemas shared by several feature modules.
    static let coreModule = "AppStoreConnectKit_Core"

    /// How a schema was assigned to its module.
    @Codable
    enum Rule: String {
        /// Referenced from exactly one module.
        case exclusive
        /// Referenced from several modules, so it is shared through Core.
        case shared
        /// Not referenced from any classified path.
        case unclassified
    }

    /// A schema and the module its Swift type is written into.
    @Codable
    struct Assignment: Equatable {
        var module: String
        /// Modules that reference the schema, directly or through another schema.
        var referencedBy: [String]
        var rule: Rule
    }

    /// Classifies every component schema of `document`.
    ///
    /// - Parameter paths: The path classification for the same document, which
    ///   provides the module of each endpoint that references a schema.
    static func classify(
        document: OpenAPIDocument,
        paths: [String: PathClassification.Assignment],
    ) -> [String: Assignment] {
        let schemas = document.components?.schemas ?? [:]
        let schemaNames = Set(schemas.map(\.0))

        var edges: [String: Set<String>] = [:]
        for (name, schema) in schemas {
            edges[name] = references(in: schema, limitedTo: schemaNames).subtracting([name])
        }

        var referencedBy: [String: Set<String>] = [:]
        for (path, pathItem) in document.paths ?? [:] {
            guard let module = paths[path]?.module else {
                continue
            }
            for schema in references(in: pathItem, limitedTo: schemaNames) {
                referencedBy[schema, default: []].insert(module)
            }
        }

        propagate(&referencedBy, along: edges)

        var assignments: [String: Assignment] = [:]
        for name in schemaNames {
            let modules = (referencedBy[name] ?? []).sorted()
            if modules.isEmpty {
                assignments[name] = Assignment(
                    module: PathClassification.unclassifiedModule,
                    referencedBy: [],
                    rule: .unclassified,
                )
            } else if modules == [PathClassification.unclassifiedModule] {
                assignments[name] = Assignment(
                    module: PathClassification.unclassifiedModule,
                    referencedBy: modules,
                    rule: .unclassified,
                )
            } else if modules.count == 1 {
                assignments[name] = Assignment(module: modules[0], referencedBy: modules, rule: .exclusive)
            } else {
                assignments[name] = Assignment(module: coreModule, referencedBy: modules, rule: .shared)
            }
        }
        return assignments
    }

    /// Propagates module needs from each schema to the schemas it references.
    private static func propagate(_ referencedBy: inout [String: Set<String>], along edges: [String: Set<String>]) {
        var queue = Array(referencedBy.keys)
        while let schema = queue.popLast() {
            let modules = referencedBy[schema] ?? []
            for target in edges[schema] ?? [] {
                let before = referencedBy[target]?.count ?? 0
                referencedBy[target, default: []].formUnion(modules)
                if referencedBy[target]?.count != before {
                    queue.append(target)
                }
            }
        }
    }

    // MARK: - Reference collection

    private static let schemaReferencePrefix = "#/components/schemas/"

    private static func schemaName(from reference: String) -> String? {
        guard reference.hasPrefix(schemaReferencePrefix) else {
            return nil
        }
        return String(reference.dropFirst(schemaReferencePrefix.count))
    }

    private static func references(in pathItem: OpenAPIDocument.PathItem, limitedTo names: Set<String>) -> Set<String> {
        var references: Set<String> = []
        collect(from: pathItem, into: &references)
        return references.intersection(names)
    }

    private static func collect(from pathItem: OpenAPIDocument.PathItem, into references: inout Set<String>) {
        for parameter in pathItem.parameters ?? [] {
            collect(from: parameter, into: &references)
        }
        let operations = [
            pathItem.get, pathItem.put, pathItem.post, pathItem.delete,
            pathItem.options, pathItem.head, pathItem.patch, pathItem.trace,
        ]
        for operation in operations.compactMap({ $0 }) {
            collect(from: operation, into: &references)
        }
    }

    private static func references(in schema: OpenAPIDocument.Schema, limitedTo names: Set<String>) -> Set<String> {
        var references: Set<String> = []
        collect(from: schema, into: &references)
        return references.intersection(names)
    }

    private static func collect(from operation: OpenAPIDocument.Operation, into references: inout Set<String>) {
        for parameter in operation.parameters ?? [] {
            collect(from: parameter, into: &references)
        }
        if let requestBody = operation.requestBody {
            collect(from: requestBody, into: &references)
        }
        for (_, response) in operation.responses {
            collect(from: response, into: &references)
        }
        for (_, callback) in operation.callbacks ?? [:] {
            for (_, pathItem) in callback {
                collect(from: pathItem, into: &references)
            }
        }
    }

    private static func collect(from parameter: OpenAPIDocument.Parameter, into references: inout Set<String>) {
        if let schema = parameter.schema {
            collect(from: schema, into: &references)
        }
        for (_, mediaType) in parameter.content ?? [:] {
            collect(from: mediaType, into: &references)
        }
    }

    private static func collect(from requestBody: OpenAPIDocument.RequestBody, into references: inout Set<String>) {
        for (_, mediaType) in requestBody.content {
            collect(from: mediaType, into: &references)
        }
    }

    private static func collect(from mediaType: OpenAPIDocument.MediaType, into references: inout Set<String>) {
        if let schema = mediaType.schema {
            collect(from: schema, into: &references)
        }
        for (_, encoding) in mediaType.encoding ?? [:] {
            collect(from: encoding, into: &references)
        }
    }

    private static func collect(from encoding: OpenAPIDocument.Encoding, into references: inout Set<String>) {
        for (_, header) in encoding.headers ?? [:] {
            collect(from: header, into: &references)
        }
    }

    private static func collect(from response: OpenAPIDocument.Response, into references: inout Set<String>) {
        for (_, header) in response.headers ?? [:] {
            collect(from: header, into: &references)
        }
        for (_, mediaType) in response.content ?? [:] {
            collect(from: mediaType, into: &references)
        }
    }

    private static func collect(from header: OpenAPIDocument.Header, into references: inout Set<String>) {
        if let schema = header.schema {
            collect(from: schema, into: &references)
        }
        for (_, mediaType) in header.content ?? [:] {
            collect(from: mediaType, into: &references)
        }
    }

    private static func collect(from schema: OpenAPIDocument.Schema, into references: inout Set<String>) {
        if let reference = schema.ref, let name = schemaName(from: reference) {
            references.insert(name)
        }
        for (_, property) in schema.properties ?? [:] {
            collect(from: property, into: &references)
        }
        if let items = schema.items {
            collect(from: items, into: &references)
        }
        if let additionalProperties = schema.additionalProperties {
            collect(from: additionalProperties, into: &references)
        }
        if let not = schema.not {
            collect(from: not, into: &references)
        }
        for composed in (schema.allOf ?? []) + (schema.oneOf ?? []) + (schema.anyOf ?? []) {
            collect(from: composed, into: &references)
        }
    }
}
