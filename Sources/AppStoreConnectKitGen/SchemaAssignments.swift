public import Foundation

/// Module assignments for OpenAPI component schemas, loaded from `assignment.json`.
///
/// `assignment.json` is written by the `moduleclassifier` executable. Its
/// `schemas` section assigns every component schema to the module that owns
/// the generated Swift type, with `referencedBy` recording the modules that
/// use it.
public struct SchemaAssignments: Sendable, Equatable {
    /// The module a schema is generated into.
    public struct Assignment: Sendable, Equatable, Hashable {
        /// The module name, e.g. `AppStoreConnectKit_Apps`.
        public var module: String
        /// Modules that reference the schema, directly or through another schema.
        public var referencedBy: [String]
        /// How the module was chosen: `exclusive`, `shared` or `unclassified`.
        public var rule: String

        public init(module: String, referencedBy: [String] = [], rule: String = "exclusive") {
            self.module = module
            self.referencedBy = referencedBy
            self.rule = rule
        }

        /// Whether the schema is not referenced from any classified path.
        public var isUnclassified: Bool {
            module == Self.unclassifiedModule || rule == "unclassified"
        }

        /// The module name used for schemas that no path references.
        public static let unclassifiedModule = "Unclassified"
    }

    /// The OpenAPI version the assignments were computed for.
    public var specVersion: String?
    /// The module assignment of each component schema, keyed by schema name.
    public var schemas: [String: Assignment]

    public init(specVersion: String? = nil, schemas: [String: Assignment]) {
        self.specVersion = specVersion
        self.schemas = schemas
    }

    /// Reads assignments from an `assignment.json` file.
    public static func read(from url: URL) throws -> SchemaAssignments {
        let document = try JSONDecoder().decode(Document.self, from: Data(contentsOf: url))
        return SchemaAssignments(
            specVersion: document.specVersion,
            schemas: document.schemas ?? [:],
        )
    }

    /// Reads assignments from an `assignment.json` file at `path`.
    public static func read(fromPath path: String) throws -> SchemaAssignments {
        try read(from: URL(filePath: path))
    }

    /// The assignment of `schema`, if `assignment.json` contains it.
    public func assignment(for schema: String) -> Assignment? {
        schemas[schema]
    }
}

extension SchemaAssignments.Assignment: Decodable {
    private enum CodingKeys: String, CodingKey {
        case module
        case referencedBy
        case rule
    }

    /// Decodes tolerant of missing fields so an older or hand-edited
    /// `assignment.json` still loads.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        module = try container.decode(String.self, forKey: .module)
        referencedBy = try container.decodeIfPresent([String].self, forKey: .referencedBy) ?? []
        rule = try container.decodeIfPresent(String.self, forKey: .rule) ?? "exclusive"
    }
}

extension SchemaAssignments {
    private struct Document: Decodable {
        var specVersion: String?
        var schemas: [String: Assignment]?
    }
}

/// Module assignments for OpenAPI paths, loaded from `assignment.json`.
///
/// The `paths` section is written by the `moduleclassifier` executable and
/// assigns every path to the module that owns its generated endpoint types.
public struct PathAssignments: Sendable, Equatable {
    /// The module a path is generated into.
    public struct Assignment: Sendable, Equatable, Hashable {
        /// The module name, e.g. `AppStoreConnectKit_Apps`.
        public var module: String
        /// The Apple documentation section of the path.
        public var section: [String]?
        /// How the module was chosen: `taxonomy`, `override` or `unclassified`.
        public var rule: String

        public init(module: String, section: [String]? = nil, rule: String = "taxonomy") {
            self.module = module
            self.section = section
            self.rule = rule
        }

        /// Whether the path is not matched by the module taxonomy.
        public var isUnclassified: Bool {
            module == Self.unclassifiedModule || rule == "unclassified"
        }

        /// The module name used for paths that no taxonomy section matches.
        public static let unclassifiedModule = "Unclassified"
    }

    /// The module assignment of each path, keyed by the OpenAPI path.
    public var paths: [String: Assignment]

    public init(paths: [String: Assignment]) {
        self.paths = paths
    }

    /// Reads path assignments from an `assignment.json` file.
    public static func read(from url: URL) throws -> PathAssignments {
        let document = try JSONDecoder().decode(Document.self, from: Data(contentsOf: url))
        return PathAssignments(paths: document.paths ?? [:])
    }

    /// Reads path assignments from an `assignment.json` file at `path`.
    public static func read(fromPath path: String) throws -> PathAssignments {
        try read(from: URL(filePath: path))
    }

    /// The assignment of `path`, if `assignment.json` contains it.
    public func assignment(for path: String) -> Assignment? {
        paths[path]
    }
}

extension PathAssignments.Assignment: Decodable {
    private enum CodingKeys: String, CodingKey {
        case module
        case section
        case rule
    }

    /// Decodes tolerant of missing fields so an older or hand-edited
    /// `assignment.json` still loads.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        module = try container.decode(String.self, forKey: .module)
        section = try container.decodeIfPresent([String].self, forKey: .section)
        rule = try container.decodeIfPresent(String.self, forKey: .rule) ?? "taxonomy"
    }
}

extension PathAssignments {
    private struct Document: Decodable {
        var paths: [String: Assignment]?
    }
}
