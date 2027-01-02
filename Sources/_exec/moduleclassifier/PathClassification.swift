import Foundation
import OpenAPISchema
import Forma
import FormaJSON

/// Assigns OpenAPI paths to modules using Apple documentation sections as the
/// primary signal.
///
/// The module layout is declared in a taxonomy file instead of being derived
/// from path counts, so module boundaries do not move when the document gains
/// or loses endpoints.
enum PathClassification {
    static let unclassifiedModule = "Unclassified"

    /// A module and the documentation sections it owns.
    @Codable
    struct Module {
        var name: String
        var sections: [String]
    }

    /// The declared module layout, loaded from `modules.json`.
    @Codable
    struct Taxonomy {
        var modules: [Module]
    }

    /// Explicit path to module exceptions, loaded from `overrides.json`.
    @Codable
    struct Overrides {
        var overrides: [String: String]

        static let empty = Overrides(overrides: [:])
    }

    /// How a path was assigned to its module.
    @Codable
    enum Rule: String {
        case taxonomy
        case override
        case unclassified
    }

    @Codable
    struct Assignment: Equatable {
        var module: String
        var section: [String]?
        var rule: Rule
    }

    /// The classification result written to `assignment.json`.
    @Codable
    struct Result {
        var specVersion: String
        var sectionsSource: String?
        var paths: [String: Assignment]
        /// Module assignment for each component schema, derived from `paths`.
        var schemas: [String: SchemaClassification.Assignment]?
    }

    // MARK: - Loading

    static func readTaxonomy(fromPath path: String) throws -> Taxonomy {
        try FormaJSON::JSONDecoder().decode(Taxonomy.self, from: Data(contentsOf: URL(filePath: path)))
    }

    static func readOverrides(fromPath path: String) throws -> Overrides {
        try FormaJSON::JSONDecoder().decode(Overrides.self, from: Data(contentsOf: URL(filePath: path)))
    }

    static func readResult(fromPath path: String) throws -> Result {
        guard FileManager.default.fileExists(atPath: path) else {
            throw ClassificationError.missingBaseline(path)
        }
        return try FormaJSON::JSONDecoder().decode(Result.self, from: Data(contentsOf: URL(filePath: path)))
    }

    static func write(_ result: Result, toPath path: String) throws {
        let url = URL(filePath: path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        var encoder = FormaJSON::JSONEncoder()
        encoder.options.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(result).write(to: url)
    }

    // MARK: - Classification

    private struct Selector {
        var components: [String]
        var module: String
    }

    /// Classifies every path of `document`.
    ///
    /// Precedence: explicit override, then the longest matching taxonomy section,
    /// then `Unclassified` so new upstream sections surface for review.
    static func classify(
        document: OpenAPIDocument,
        sections: AppleDocumentationSections.Sections,
        taxonomy: Taxonomy,
        overrides: Overrides = .empty,
    ) throws -> Result {
        let selectors = try selectorIndex(for: taxonomy)
        let moduleNames = Set(taxonomy.modules.map(\.name))
        let overrideIndex = try overrideIndex(for: overrides, moduleNames: moduleNames)
        let sectionIndex = try sectionIndex(for: sections.paths)

        var assignments: [String: Assignment] = [:]
        for (path, _) in document.paths ?? [:] {
            let key = normalize(path: path)
            let section = sectionIndex[key]
            if let module = overrideIndex[key] {
                assignments[path] = Assignment(module: module, section: section, rule: .override)
            } else if let section, let module = module(for: section, selectors: selectors) {
                assignments[path] = Assignment(module: module, section: section, rule: .taxonomy)
            } else {
                assignments[path] = Assignment(module: unclassifiedModule, section: section, rule: .unclassified)
            }
        }

        return Result(
            specVersion: document.info.version,
            sectionsSource: sections.source,
            paths: assignments,
            schemas: SchemaClassification.classify(document: document, paths: assignments),
        )
    }

    private static func selectorIndex(for taxonomy: Taxonomy) throws -> [Selector] {
        var moduleNames: Set<String> = []
        var owners: [String: String] = [:]
        var selectors: [Selector] = []
        for module in taxonomy.modules {
            guard !module.name.isEmpty else {
                throw ClassificationError.emptyModuleName
            }
            guard moduleNames.insert(module.name).inserted else {
                throw ClassificationError.duplicateModule(module.name)
            }
            for section in module.sections {
                let components = normalize(selector: section)
                guard !components.isEmpty else {
                    throw ClassificationError.emptySelector(module.name)
                }
                let key = components.joined(separator: "/")
                if let owner = owners[key] {
                    throw ClassificationError.duplicateSelector(section, owner, module.name)
                }
                owners[key] = module.name
                selectors.append(Selector(components: components, module: module.name))
            }
        }
        return selectors
    }

    private static func overrideIndex(for overrides: Overrides, moduleNames: Set<String>) throws -> [String: String] {
        var index: [String: String] = [:]
        for (path, module) in overrides.overrides {
            guard moduleNames.contains(module) else {
                throw ClassificationError.unknownOverrideModule(path: path, module: module)
            }
            let key = normalize(path: path)
            if let existing = index[key], existing != module {
                throw ClassificationError.conflictingOverride(path)
            }
            index[key] = module
        }
        return index
    }

    private static func sectionIndex(for sections: [String: [String]]) throws -> [String: [String]] {
        var index: [String: [String]] = [:]
        for (path, section) in sections {
            let key = normalize(path: path)
            if let existing = index[key], existing != section {
                throw ClassificationError.conflictingSection(path)
            }
            index[key] = section
        }
        return index
    }

    private static func module(for section: [String], selectors: [Selector]) -> String? {
        let components = normalize(section: section)
        return
            selectors
            .filter { selector in
                components.count >= selector.components.count
                    && components.prefix(selector.components.count).elementsEqual(selector.components)
            }
            .sorted { lhs, rhs in
                if lhs.components.count != rhs.components.count {
                    return lhs.components.count > rhs.components.count
                }
                return lhs.module < rhs.module
            }
            .first?
            .module
    }

    // MARK: - Normalization

    /// Normalizes a path key for comparison: no leading slash, lowercase, and
    /// every `{parameter}` placeholder collapsed to `{}`.
    static func normalize(path: String) -> String {
        let key = path.hasPrefix("/") ? String(path.dropFirst()) : path
        return key.lowercased().replacingOccurrences(
            of: #"\{[^}]+\}"#,
            with: "{}",
            options: .regularExpression,
        )
    }

    static func normalize(section: [String]) -> [String] {
        section.map { $0.precomposedStringWithCanonicalMapping.lowercased() }
    }

    static func normalize(selector: String) -> [String] {
        normalize(section: selector.split(separator: "/").map(String.init))
    }

    // MARK: - Drift

    struct Drift {
        struct Move {
            var path: String
            var from: String
            var to: String
        }

        struct Rename {
            var from: String
            var to: String
            var similarity: Double
        }

        struct SchemaMove {
            var schema: String
            var from: String
            var to: String
        }

        var added: [String] = []
        var removed: [String] = []
        var moved: [Move] = []
        var renames: [Rename] = []
        var addedSchemas: [String] = []
        var removedSchemas: [String] = []
        var movedSchemas: [SchemaMove] = []

        var isEmpty: Bool {
            added.isEmpty && removed.isEmpty && moved.isEmpty && renames.isEmpty
                && addedSchemas.isEmpty && removedSchemas.isEmpty && movedSchemas.isEmpty
        }
    }

    /// Compares two results by path, reporting additions, removals, moves and
    /// module renames (matched by endpoint set similarity).
    static func drift(between baseline: Result, and current: Result) -> Drift {
        var drift = Drift()
        drift.added = current.paths.keys.filter { baseline.paths[$0] == nil }.sorted()
        drift.removed = baseline.paths.keys.filter { current.paths[$0] == nil }.sorted()
        drift.moved = baseline.paths.keys.sorted().compactMap { path in
            guard let old = baseline.paths[path],
                let new = current.paths[path],
                old.module != new.module
            else {
                return nil
            }
            return Drift.Move(path: path, from: old.module, to: new.module)
        }
        drift.renames = renames(between: baseline, and: current)

        // Older baselines only recorded paths; schema drift is compared once the
        // baseline contains schema assignments.
        if let old = baseline.schemas, let new = current.schemas {
            drift.addedSchemas = new.keys.filter { old[$0] == nil }.sorted()
            drift.removedSchemas = old.keys.filter { new[$0] == nil }.sorted()
            drift.movedSchemas = old.keys.sorted().compactMap { schema in
                guard let from = old[schema], let to = new[schema], from.module != to.module else {
                    return nil
                }
                return Drift.SchemaMove(schema: schema, from: from.module, to: to.module)
            }
        }
        return drift
    }

    private static func renames(between baseline: Result, and current: Result) -> [Drift.Rename] {
        let old = modulesByPath(baseline)
        let new = modulesByPath(current)
        let removed = Set(old.keys).subtracting(new.keys)
        let added = Set(new.keys).subtracting(old.keys)

        var candidates: [(from: String, to: String, similarity: Double)] = []
        for from in removed {
            for to in added {
                let a = old[from] ?? []
                let b = new[to] ?? []
                let union = a.union(b).count
                guard union > 0 else {
                    continue
                }
                let similarity = Double(a.intersection(b).count) / Double(union)
                if similarity >= 0.5 {
                    candidates.append((from, to, similarity))
                }
            }
        }
        candidates.sort { lhs, rhs in
            if lhs.similarity != rhs.similarity {
                return lhs.similarity > rhs.similarity
            }
            return (lhs.from, lhs.to) < (rhs.from, rhs.to)
        }

        var usedOld: Set<String> = []
        var usedNew: Set<String> = []
        var renames: [Drift.Rename] = []
        for candidate in candidates where !usedOld.contains(candidate.from) && !usedNew.contains(candidate.to) {
            usedOld.insert(candidate.from)
            usedNew.insert(candidate.to)
            renames.append(Drift.Rename(from: candidate.from, to: candidate.to, similarity: candidate.similarity))
        }
        return renames
    }

    private static func modulesByPath(_ result: Result) -> [String: Set<String>] {
        var modules: [String: Set<String>] = [:]
        for (path, assignment) in result.paths {
            modules[assignment.module, default: []].insert(path)
        }
        return modules
    }

    // MARK: - Printing

    static func printSummary(_ result: Result, sections: AppleDocumentationSections.Sections) {
        var counts: [String: Int] = [:]
        for assignment in result.paths.values {
            counts[assignment.module, default: 0] += 1
        }
        let ordered = counts.sorted { lhs, rhs in
            lhs.value != rhs.value ? lhs.value > rhs.value : lhs.key < rhs.key
        }
        print("Classified \(result.paths.count) paths into \(ordered.count) modules")
        for (module, count) in ordered {
            print("  \(module): \(count)")
        }

        let unclassified = result.paths.filter { $0.value.rule == .unclassified }.keys.sorted()
        if !unclassified.isEmpty {
            print("  Unclassified paths: \(unclassified.count)")
            for path in unclassified.prefix(20) {
                print("    \(path)")
            }
            if unclassified.count > 20 {
                print("    ... and \(unclassified.count - 20) more")
            }
        }

        let undocumented = result.paths.filter { $0.value.rule != .override && $0.value.section == nil }.count
        if undocumented > 0 {
            print("  Paths without a documentation section: \(undocumented)")
        }

        let classified = Set(result.paths.keys.map(normalize(path:)))
        let missing = sections.paths.keys.map(normalize(path:)).filter { !classified.contains($0) }.sorted()
        if !missing.isEmpty {
            print("  Documentation endpoints not in the document: \(missing.count)")
        }

        if let schemas = result.schemas {
            let exclusive = schemas.values.filter { $0.rule == .exclusive }.count
            let shared = schemas.values.filter { $0.rule == .shared }.count
            let unclassified = schemas.filter { $0.value.rule == .unclassified }.keys.sorted()
            print(
                "Classified \(schemas.count) schemas: \(exclusive) module-specific,"
                    + " \(shared) shared (\(SchemaClassification.coreModule)),"
                    + " \(unclassified.count) unclassified"
            )
            for schema in unclassified.prefix(20) {
                print("    \(schema)")
            }
            if unclassified.count > 20 {
                print("    ... and \(unclassified.count - 20) more")
            }
        }
    }

    static func printDrift(_ drift: Drift) {
        guard !drift.isEmpty else {
            print("No drift")
            return
        }
        print("Drift detected")
        if !drift.renames.isEmpty {
            print("  Renamed modules: \(drift.renames.count)")
            for rename in drift.renames {
                print("    \(rename.from) -> \(rename.to) (\(Int(rename.similarity * 100))% similar)")
            }
        }
        print("  Added paths: \(drift.added.count)")
        for path in drift.added.prefix(20) {
            print("    + \(path)")
        }
        print("  Removed paths: \(drift.removed.count)")
        for path in drift.removed.prefix(20) {
            print("    - \(path)")
        }
        print("  Moved paths: \(drift.moved.count)")
        for move in drift.moved.prefix(20) {
            print("    \(move.path): \(move.from) -> \(move.to)")
        }
        print("  Added schemas: \(drift.addedSchemas.count)")
        for schema in drift.addedSchemas.prefix(20) {
            print("    + \(schema)")
        }
        print("  Removed schemas: \(drift.removedSchemas.count)")
        for schema in drift.removedSchemas.prefix(20) {
            print("    - \(schema)")
        }
        print("  Moved schemas: \(drift.movedSchemas.count)")
        for move in drift.movedSchemas.prefix(20) {
            print("    \(move.schema): \(move.from) -> \(move.to)")
        }
        let hidden =
            max(0, drift.added.count - 20)
            + max(0, drift.removed.count - 20)
            + max(0, drift.moved.count - 20)
            + max(0, drift.addedSchemas.count - 20)
            + max(0, drift.removedSchemas.count - 20)
            + max(0, drift.movedSchemas.count - 20)
        if hidden > 0 {
            print("    ... and \(hidden) more")
        }
    }
}

enum ClassificationError: Error, CustomStringConvertible {
    case emptyModuleName
    case emptySelector(String)
    case duplicateModule(String)
    case duplicateSelector(String, String, String)
    case unknownOverrideModule(path: String, module: String)
    case conflictingOverride(String)
    case conflictingSection(String)
    case missingBaseline(String)

    var description: String {
        switch self {
        case .emptyModuleName:
            "taxonomy contains an empty module name"
        case .emptySelector(let module):
            "module \(module) contains an empty section selector"
        case .duplicateModule(let module):
            "module \(module) is declared more than once"
        case .duplicateSelector(let selector, let first, let second):
            "section selector \(selector) is declared by both \(first) and \(second)"
        case .unknownOverrideModule(let path, let module):
            "override for \(path) names unknown module \(module)"
        case .conflictingOverride(let path):
            "overrides contain conflicting modules for \(path)"
        case .conflictingSection(let path):
            "documentation sections contain conflicting entries for \(path)"
        case .missingBaseline(let path):
            "baseline assignment not found at \(path); run without --check first"
        }
    }
}
