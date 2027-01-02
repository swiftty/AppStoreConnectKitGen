import ArgumentParser
import Foundation
import Forma
import FormaJSON
import OpenAPISchema

/// Expands a leading tilde in a path argument the way a shell would.
private func expandTilde(_ path: String) -> String {
    (path as NSString).expandingTildeInPath
}

@main
struct Main: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "moduleclassifier",
        abstract: "Loads an OpenAPI document and groups or classifies its paths.",
    )

    @Argument(help: "Path to the OpenAPI JSON document.", transform: expandTilde)
    var path: String

    @Option(
        help: "Group paths by Apple documentation sections (fetches and writes the file when missing).",
        transform: expandTilde,
    )
    var sections: String?

    @Option(help: "Classify paths into the modules declared by the taxonomy.", transform: expandTilde)
    var modules: String?

    @Option(help: "Path to module exceptions used with --modules.", transform: expandTilde)
    var overrides: String?

    @Option(help: "Write the path and schema classification result (requires --modules).", transform: expandTilde)
    var output: String?

    @Flag(help: "Compare with the existing --output file instead of writing it.")
    var check = false

    func validate() throws {
        if modules != nil && sections == nil {
            throw ValidationError("--modules requires --sections")
        }
        if overrides != nil && modules == nil {
            throw ValidationError("--overrides requires --modules")
        }
        if output != nil && modules == nil {
            throw ValidationError("--output requires --modules")
        }
        if check && output == nil {
            throw ValidationError("--check requires --output")
        }
    }

    func run() async throws {
        let clock = ContinuousClock()
        let start = clock.now
        let document = try Self.loadDocument(atPath: path, usesStandard: false)
        let loadTime = clock.now - start
        Self.printSummary(of: document, atPath: path, loadTime: loadTime)

        guard let sectionsPath = sections else {
            return
        }
        let sections: AppleDocumentationSections.Sections
        if let loaded = try? Self.readSections(fromPath: sectionsPath) {
            sections = loaded
        } else {
            sections = try await AppleDocumentationSections.fetch()
            try Self.writeSections(sections, toPath: sectionsPath)
            print("Fetched \(sections.paths.count) documentation endpoints into \(sectionsPath)")
        }

        if let modulesPath = modules {
            try Self.classify(
                document: document,
                sections: sections,
                modulesPath: modulesPath,
                overridesPath: overrides,
                outputPath: output,
                checks: check,
            )
        } else {
            Self.printGrouping(Self.group(document: document, by: sections.paths))
        }
    }

    /// Reads and decodes the OpenAPI JSON document at `path`.
    private static func loadDocument(atPath path: String, usesStandard: Bool) throws -> OpenAPIDocument {
        let data = try Data(contentsOf: URL(filePath: path))
        if usesStandard {
            return try Foundation::JSONDecoder().decode(OpenAPIDocument.self, from: data)
        } else {
            return try FormaJSON::JSONDecoder().decode(OpenAPIDocument.self, from: data)
        }
    }

    private static func readSections(fromPath path: String) throws -> AppleDocumentationSections.Sections {
        let data = try Data(contentsOf: URL(filePath: path))
        return try FormaJSON::JSONDecoder().decode(AppleDocumentationSections.Sections.self, from: data)
    }

    private static func writeSections(_ sections: AppleDocumentationSections.Sections, toPath path: String) throws {
        let url = URL(filePath: path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        var encoder = FormaJSON::JSONEncoder()
        encoder.options.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(sections).write(to: url)
    }

    /// Classifies the document's paths into the modules declared by `modulesPath`.
    ///
    /// With `outputPath` the result is written, or compared with the existing file
    /// when `checks` is set.
    private static func classify(
        document: OpenAPIDocument,
        sections: AppleDocumentationSections.Sections,
        modulesPath: String,
        overridesPath: String?,
        outputPath: String?,
        checks: Bool,
    ) throws {
        let taxonomy = try PathClassification.readTaxonomy(fromPath: modulesPath)
        let overrides: PathClassification.Overrides
        if let overridesPath {
            overrides = try PathClassification.readOverrides(fromPath: overridesPath)
        } else {
            overrides = .empty
        }
        let result = try PathClassification.classify(
            document: document,
            sections: sections,
            taxonomy: taxonomy,
            overrides: overrides,
        )
        PathClassification.printSummary(result, sections: sections)

        guard let outputPath else {
            return
        }
        if checks {
            let baseline = try PathClassification.readResult(fromPath: outputPath)
            let drift = PathClassification.drift(between: baseline, and: result)
            PathClassification.printDrift(drift)
            guard drift.isEmpty else {
                throw ExitCode.failure
            }
        } else {
            try PathClassification.write(result, toPath: outputPath)
            let schemaCount = result.schemas?.count ?? 0
            print("Wrote \(result.paths.count) path assignments and \(schemaCount) schema assignments to \(outputPath)")
        }
    }

    private static func printSummary(
        of document: OpenAPIDocument,
        atPath path: String,
        loadTime: Duration,
    ) {
        print("Loaded \(path)")
        print("  OpenAPI: \(document.openapi)")
        print("  Title: \(document.info.title)")
        print("  Version: \(document.info.version)")
        print("  Paths: \(document.paths?.count ?? 0)")
        print("  Schemas: \(document.components?.schemas?.count ?? 0)")
        print("  Load time: \(String(format: "%.2f", milliseconds(of: loadTime))) ms")
    }

    private static func milliseconds(of duration: Duration) -> Double {
        let components = duration.components
        return Double(components.seconds) * 1_000
            + Double(components.attoseconds) / 1_000_000_000_000_000
    }

    /// The document's paths grouped by the Apple documentation section hierarchy.
    private struct Grouping {
        var root = GroupNode()
        var matchedPaths = 0
        var unmatchedPaths: [String] = []
        var missingSections: [String] = []
    }

    /// A node of the documentation section tree holding the paths in that section.
    private struct GroupNode {
        var children: [String: GroupNode] = [:]
        var paths: [String] = []

        var pathCount: Int {
            paths.count + children.values.reduce(0) { $0 + $1.pathCount }
        }

        mutating func insert(_ path: String, at sections: ArraySlice<String>) {
            guard let section = sections.first else {
                paths.append(path)
                return
            }
            children[section, default: GroupNode()].insert(path, at: sections.dropFirst())
        }
    }

    /// Groups the document's paths by the documentation sections recorded in `sections`.
    ///
    /// Documentation keys omit the leading slash and use lowercase slugs
    /// (for example `v1/apps/{id}`), so paths are normalized before lookup.
    private static func group(
        document: OpenAPIDocument,
        by sections: [String: [String]],
    ) -> Grouping {
        var grouping = Grouping()
        var sectionsByKey: [String: [String]] = [:]
        for (key, value) in sections {
            sectionsByKey[PathClassification.normalize(path: key)] = value
        }

        var matchedKeys: Set<String> = []
        for (path, _) in document.paths ?? [:] {
            let key = PathClassification.normalize(path: path)
            guard let section = sectionsByKey[key] else {
                grouping.unmatchedPaths.append(path)
                continue
            }
            matchedKeys.insert(key)
            grouping.root.insert(path, at: section[...])
            grouping.matchedPaths += 1
        }

        grouping.missingSections = sectionsByKey.keys.filter { !matchedKeys.contains($0) }.sorted()
        return grouping
    }

    private static func printGrouping(_ grouping: Grouping) {
        print("Grouped paths by documentation section")
        print("  Matched paths: \(grouping.matchedPaths)")
        print("  Unmatched paths: \(grouping.unmatchedPaths.count)")
        print("  Documentation endpoints not in the document: \(grouping.missingSections.count)")
        for path in grouping.unmatchedPaths {
            print("    unmatched: \(path)")
        }
        for key in grouping.missingSections {
            print("    missing: \(key)")
        }
        print()
        for (name, node) in grouping.root.children.sorted(by: { $0.key < $1.key }) {
            printGroup(node, name: name, depth: 0)
        }
        for path in grouping.root.paths.sorted() {
            print(path)
        }
    }

    private static func printGroup(_ node: GroupNode, name: String, depth: Int) {
        let indent = String(repeating: "  ", count: depth)
        print("\(indent)\(name) (\(node.pathCount))")
        for path in node.paths.sorted() {
            print("\(indent)  \(path)")
        }
        for (child, node) in node.children.sorted(by: { $0.key < $1.key }) {
            printGroup(node, name: child, depth: depth + 1)
        }
    }
}
