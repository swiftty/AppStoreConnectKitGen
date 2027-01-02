import AppStoreConnectKitGen
import ArgumentParser
import Forma
import FormaJSON
import Foundation
import OpenAPISchema

/// Expands a leading tilde in a path argument the way a shell would.
private func expandTilde(_ path: String) -> String {
    (path as NSString).expandingTildeInPath
}

@main
struct ASCKitGen: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "asckitgen",
        abstract: "Generates Swift sources from an App Store Connect OpenAPI document.",
        subcommands: [Schemas.self, Endpoints.self, Generate.self],
        defaultSubcommand: Schemas.self,
    )
}

// MARK: - Commands

/// Writes one Swift file per component schema into its assigned module.
struct Schemas: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Writes component schemas as Swift files into the modules assigned by assignment.json."
    )

    @Argument(help: "Path to the OpenAPI JSON document.", transform: expandTilde)
    var document: String

    @Option(
        name: .customLong("assignment"),
        help: "Path to assignment.json.",
        transform: expandTilde,
    )
    var assignment: String = "assignment.json"

    @Option(
        name: [.short, .long],
        help: "Root directory of the generated package.",
        transform: expandTilde,
    )
    var output: String

    @Option(help: "Only write the schema with this name. Can be repeated.")
    var schema: [String] = []

    @Option(
        name: .customLong("template"),
        help: "Path to the Package.swift template. Defaults to the bundled Package.template.swift.",
        transform: expandTilde,
    )
    var packageTemplate: String?

    func run() throws {
        try writeSchemas(
            document: loadDocument(atPath: document),
            assignment: assignment,
            output: URL(filePath: output),
            schemaFilter: schema,
            packageTemplate: packageTemplate,
        )
    }
}

/// Writes one Swift endpoint per OpenAPI operation into its assigned module.
struct Endpoints: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Writes endpoints as Swift files into the modules assigned by assignment.json."
    )

    @Argument(help: "Path to the OpenAPI JSON document.", transform: expandTilde)
    var document: String

    @Option(
        name: .customLong("assignment"),
        help: "Path to assignment.json.",
        transform: expandTilde,
    )
    var assignment: String = "assignment.json"

    @Option(
        name: [.short, .long],
        help: "Root directory of the generated package.",
        transform: expandTilde,
    )
    var output: String

    @Option(help: "Only write the endpoint with this type name. Can be repeated.")
    var endpoint: [String] = []

    func run() throws {
        try writeEndpoints(
            document: loadDocument(atPath: document),
            assignment: assignment,
            output: URL(filePath: output),
            endpointFilter: endpoint,
        )
    }
}

/// Writes both schemas and endpoints.
struct Generate: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Writes component schemas and endpoints into the modules assigned by assignment.json."
    )

    @Argument(help: "Path to the OpenAPI JSON document.", transform: expandTilde)
    var document: String

    @Option(
        name: .customLong("assignment"),
        help: "Path to assignment.json.",
        transform: expandTilde,
    )
    var assignment: String = "assignment.json"

    @Option(
        name: [.short, .long],
        help: "Root directory of the generated package.",
        transform: expandTilde,
    )
    var output: String

    @Option(help: "Only write the schema with this name. Can be repeated.")
    var schema: [String] = []

    @Option(help: "Only write the endpoint with this type name. Can be repeated.")
    var endpoint: [String] = []

    @Option(
        name: .customLong("template"),
        help: "Path to the Package.swift template. Defaults to the bundled Package.template.swift.",
        transform: expandTilde,
    )
    var packageTemplate: String?

    func run() throws {
        let openAPI = try loadDocument(atPath: document)
        let outputURL = URL(filePath: output)
        try writeSchemas(
            document: openAPI,
            assignment: assignment,
            output: outputURL,
            schemaFilter: schema,
            packageTemplate: packageTemplate,
        )
        try writeEndpoints(
            document: openAPI,
            assignment: assignment,
            output: outputURL,
            endpointFilter: endpoint,
        )
    }
}

// MARK: - Generation

private func loadDocument(atPath path: String) throws -> OpenAPIDocument {
    let data = try Data(contentsOf: URL(filePath: path))
    return try FormaJSON::JSONDecoder().decode(OpenAPIDocument.self, from: data)
}

/// Writes the schema files, the umbrella module and the package manifest.
private func writeSchemas(
    document: OpenAPIDocument,
    assignment: String,
    output: URL,
    schemaFilter: [String],
    packageTemplate: String?,
) throws {
    let assignments = try SchemaAssignments.read(fromPath: assignment)
    let pathAssignments = try PathAssignments.read(fromPath: assignment)
    let generator = SchemaGenerator(document: document, assignments: assignments)

    let interfaces = try generator.interfaces()
    let selected = interfaces.filter { schemaFilter.isEmpty || schemaFilter.contains($0.name) }
    guard !selected.isEmpty else {
        print("No schemas matched")
        return
    }

    var counts: [String: Int] = [:]
    for interface in selected {
        try interface.write(to: output)
        counts[interface.module.name, default: 0] += 1
    }

    print("Wrote \(selected.count) schema files to \(output.path(percentEncoded: false))")
    for (module, count) in counts.sorted(by: { $0.key < $1.key }) {
        print("  \(module): \(count)")
    }

    let linkURL = try LinkInterface.write(to: output)
    print("Wrote \(linkURL.lastPathComponent) to \(LinkInterface.module.name)")

    let apiVersion = APIVersionInterface(version: document.info.version)
    let apiVersionURL = try apiVersion.write(to: output)
    print(
        "Wrote \(apiVersionURL.lastPathComponent) for App Store Connect API \(apiVersion.version)"
    )

    let manifest = PackageManifest(
        template: try loadTemplate(at: packageTemplate),
        modules: packageModules(from: interfaces, pathAssignments: pathAssignments),
    )
    let manifestURL = try manifest.write(to: output)
    print("Wrote \(manifestURL.lastPathComponent) with \(manifest.modules.count) modules")

    let umbrella = AppStoreConnectKitInterface(
        modules: interfaces.map(\.module) + pathModules(from: pathAssignments)
            + [.appStoreConnectKitRuntime]
    )
    let umbrellaURL = try umbrella.write(to: output)
    print("Wrote \(umbrellaURL.lastPathComponent) re-exporting \(umbrella.orderedModules.count) modules")
}

/// Writes the endpoint files and the `Endpoint` protocol they conform to.
private func writeEndpoints(
    document: OpenAPIDocument,
    assignment: String,
    output: URL,
    endpointFilter: [String],
) throws {
    let generator = EndpointGenerator(
        document: document,
        pathAssignments: try PathAssignments.read(fromPath: assignment),
        schemaAssignments: try SchemaAssignments.read(fromPath: assignment),
    )

    let files = try generator.sourceFiles().filter {
        endpointFilter.isEmpty || endpointFilter.contains($0.name)
    }
    guard !files.isEmpty else {
        print("No endpoints matched")
        return
    }

    var counts: [String: Int] = [:]
    for file in files {
        try file.write(to: output)
        counts[file.module.name, default: 0] += 1
    }

    print("Wrote \(files.count) endpoint files to \(output.path(percentEncoded: false))")
    for (module, count) in counts.sorted(by: { $0.key < $1.key }) {
        print("  \(module): \(count)")
    }
}

/// The modules that endpoint files are generated into.
private func pathModules(from assignments: PathAssignments) -> [GeneratedModule] {
    assignments.paths.values
        .filter { !$0.isUnclassified }
        .map { GeneratedModule($0.module) }
}

/// The modules of the generated package and the modules their files import.
private func packageModules(
    from interfaces: [SchemaInterface],
    pathAssignments: PathAssignments,
) -> [PackageManifest.Module] {
    var dependencies: [String: Set<String>] = [:]
    for interface in interfaces {
        dependencies[interface.module.name, default: []].formUnion(interface.imports.map(\.name))
    }
    for module in pathModules(from: pathAssignments) {
        dependencies[module.name] = dependencies[module.name] ?? []
        // Endpoints conform to `Endpoint`, declared by the runtime module.
        dependencies[module.name, default: []].insert(GeneratedModule.appStoreConnectKitRuntime.name)
    }
    // The runtime module ships the `Endpoint` protocol and other fixed sources,
    // and imports the core module that declares the shared schemas.
    dependencies[GeneratedModule.appStoreConnectKitRuntime.name, default: []].insert(
        GeneratedModule.appStoreConnectKitCore.name
    )
    // Every module also ships endpoints, which import the core module for schemas.
    for name in dependencies.keys
    where name != GeneratedModule.appStoreConnectKitCore.name
        && name != GeneratedModule.appStoreConnectKitRuntime.name
    {
        dependencies[name, default: []].insert(GeneratedModule.appStoreConnectKitCore.name)
    }
    return dependencies.map { name, imports in
        PackageManifest.Module(name: name, dependencies: imports.sorted())
    }
}

private func loadTemplate(at path: String?) throws -> String {
    if let path {
        return try String(contentsOf: URL(filePath: path), encoding: .utf8)
    }
    guard
        let url = Bundle.module.url(
            forResource: "Package.template",
            withExtension: "swift",
            subdirectory: "Resources",
        )
    else {
        throw CocoaError(.fileNoSuchFile)
    }
    return try String(contentsOf: url, encoding: .utf8)
}
