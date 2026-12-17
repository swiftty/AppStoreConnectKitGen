public import Foundation
package import OpenAPISchema
import SwiftSyntax
import SwiftSyntaxBuilder

/// The HTTP methods an endpoint can be generated for.
enum HTTPMethod: String, CaseIterable, Sendable {
    case get = "GET"
    case put = "PUT"
    case post = "POST"
    case delete = "DELETE"
    case options = "OPTIONS"
    case head = "HEAD"
    case patch = "PATCH"
    case trace = "TRACE"

    /// The operation of `pathItem` for this method.
    func operation(in pathItem: OpenAPIDocument.PathItem) -> OpenAPIDocument.Operation? {
        switch self {
        case .get: pathItem.get
        case .put: pathItem.put
        case .post: pathItem.post
        case .delete: pathItem.delete
        case .options: pathItem.options
        case .head: pathItem.head
        case .patch: pathItem.patch
        case .trace: pathItem.trace
        }
    }
}

/// A generated endpoint source file.
public struct EndpointSourceFile: Sendable {
    /// The endpoint type name.
    public let name: String
    /// The OpenAPI path the endpoint belongs to.
    public let path: String
    /// The HTTP method, e.g. `GET`.
    public let method: String
    /// The module the file is written into.
    public let module: GeneratedModule
    /// Modules imported by the file.
    public let imports: [GeneratedModule]
    /// The rendered declaration of the endpoint.
    public let sourceFile: SwiftSourceFile

    package init(
        name: String,
        path: String,
        method: String,
        module: GeneratedModule,
        imports: [GeneratedModule],
        sourceFile: SwiftSourceFile,
    ) {
        self.name = name
        self.path = path
        self.method = method
        self.module = module
        self.imports = imports
        self.sourceFile = sourceFile
    }

    /// The file name, e.g. `AccessibilityDeclarationsGetInstance.swift`.
    public var fileName: String {
        "\(name).swift"
    }

    /// Renders the file as Swift source text.
    public func render() -> String {
        sourceFile.render(using: GeneratedCodeFormat())
    }

    /// Writes the file to `<outputPath>/Sources/<module>/Paths/<fileName>`.
    ///
    /// - Parameter outputPath: The root of the generated package.
    /// - Returns: The URL of the written file.
    @discardableResult
    public func write(to outputPath: URL) throws -> URL {
        let directory = module.sourcesDirectory(in: outputPath).appending(path: "Paths")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: fileName)
        try render().write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

/// Generates ``EndpointSourceFile`` files for every operation of a document,
/// using the path assignments from `assignment.json`.
public struct EndpointGenerator {
    package var document: OpenAPIDocument
    /// The path module assignments, usually read with
    /// ``PathAssignments/read(from:)``.
    public var pathAssignments: PathAssignments
    /// The schema module assignments, used for the imports of referenced types.
    public var schemaAssignments: SchemaAssignments

    package init(
        document: OpenAPIDocument,
        pathAssignments: PathAssignments,
        schemaAssignments: SchemaAssignments,
    ) {
        self.document = document
        self.pathAssignments = pathAssignments
        self.schemaAssignments = schemaAssignments
    }

    /// Creates the source file of every operation, in document order.
    ///
    /// Operations of paths assigned to `Unclassified` are skipped.
    ///
    /// - Throws: ``EndpointGenerationError/missingAssignment(_:)`` when a path
    ///   is not listed in `assignment.json`.
    public func sourceFiles() throws -> [EndpointSourceFile] {
        let mapper = EndpointMapper(document: document)
        var names = NameScope()
        var files: [EndpointSourceFile] = []
        for (path, pathItem) in document.paths ?? [:] {
            guard let assignment = pathAssignments.assignment(for: path) else {
                throw EndpointGenerationError.missingAssignment(path)
            }
            guard !assignment.isUnclassified else {
                continue
            }
            let module = GeneratedModule(assignment.module)
            for method in HTTPMethod.allCases {
                guard let operation = method.operation(in: pathItem) else {
                    continue
                }
                let name = names.unique(
                    SwiftName.typeName(from: operation.operationId ?? "\(method.rawValue)\(path)")
                )
                let mapping = mapper.map(
                    path: path,
                    method: method,
                    operation: operation,
                    pathItem: pathItem,
                    name: name,
                )
                let imports = importModules(for: mapping.referencedSchemas, ownModule: module)
                var declarations = mapping.declarations
                if let first = declarations.first {
                    declarations[0] = first.with(\.leadingTrivia, .newlines(2) + first.leadingTrivia)
                }
                files.append(
                    EndpointSourceFile(
                        name: name,
                        path: path,
                        method: method.rawValue,
                        module: module,
                        imports: imports,
                        sourceFile: SwiftSourceFile(
                            syntax: SourceFileSyntax {
                                FoundationImports.foundation
                                FoundationImports.foundationNetworking
                                for imported in imports {
                                    importDeclaration(imported)
                                }
                                for declaration in spacedDeclarations(declarations) {
                                    declaration
                                }
                            }
                        ),
                    )
                )
            }
        }
        return files
    }

    /// Writes every endpoint source file into its assigned module.
    ///
    /// - Parameter outputPath: The root of the generated package.
    /// - Returns: The URLs of the written files.
    @discardableResult
    public func write(to outputPath: URL) throws -> [URL] {
        try sourceFiles().map { try $0.write(to: outputPath) }
    }

    /// The modules referenced by `schemas`, plus the core module that declares
    /// the `Endpoint` protocol, excluding the module being generated.
    private func importModules(for schemas: Set<String>, ownModule: GeneratedModule) -> [GeneratedModule] {
        var modules: Set<String> = []
        for schema in schemas {
            if let module = schemaAssignments.schemas[schema]?.module {
                modules.insert(module)
            }
        }
        if ownModule != .appStoreConnectKitCore {
            modules.insert(GeneratedModule.appStoreConnectKitCore.name)
        }
        // Every endpoint conforms to `Endpoint`, which the runtime module declares.
        if ownModule != .appStoreConnectKitRuntime {
            modules.insert(GeneratedModule.appStoreConnectKitRuntime.name)
        }
        modules.remove(ownModule.name)
        return modules.sorted().map(GeneratedModule.init)
    }

    private func importDeclaration(_ module: GeneratedModule) -> ImportDeclSyntax {
        ImportDeclSyntax(
            path: ImportPathComponentListSyntax {
                ImportPathComponentSyntax(name: .identifier(module.name))
            }
        )
    }
}

/// Errors raised while generating endpoints.
public enum EndpointGenerationError: Error, CustomStringConvertible {
    /// The path is not listed in `assignment.json`.
    case missingAssignment(String)

    public var description: String {
        switch self {
        case .missingAssignment(let path):
            "no module assignment for path \(path); run moduleclassifier to update assignment.json"
        }
    }
}

// MARK: - Mapping

/// The generated declarations of one operation and the schemas it references.
struct EndpointMapping {
    var declarations: [DeclSyntax]
    var referencedSchemas: Set<String>
}

/// Maps an OpenAPI operation to a Swift type conforming to `Endpoint`.
struct EndpointMapper {
    let document: OpenAPIDocument
    let schemaMapper: SchemaMapper

    init(document: OpenAPIDocument) {
        self.document = document
        self.schemaMapper = SchemaMapper(document: document)
    }

    func map(
        path: String,
        method: HTTPMethod,
        operation: OpenAPIDocument.Operation,
        pathItem: OpenAPIDocument.PathItem,
        name: String,
    ) -> EndpointMapping {
        var referencedSchemas: Set<String> = []
        var extensions: [DeclSyntax] = []
        var extraDeclarations: [DeclSyntax] = []
        var typeScope = NameScope(reserved: ["Parameters"])
        var propertyScope = NameScope(reserved: ["path", "parameters"], includesBuiltinTypeNames: false)

        let parameters = Self.mergedParameters(pathItem: pathItem, operation: operation)

        var pathParameters: [EndpointParameter] = []
        for parameter in parameters where parameter.location == "path" {
            let mapped = parameter.schema.map {
                schemaMapper.map($0, named: typeScope.unique(SwiftName.typeName(from: parameter.name)))
            }
            if let schema = parameter.schema {
                referencedSchemas.formUnion(SchemaReferences.names(in: schema))
            }
            pathParameters.append(
                EndpointParameter(
                    key: parameter.name,
                    name: propertyScope.unique(SwiftName.propertyName(from: parameter.name)),
                    type: mapped?.type ?? .string,
                    required: true,
                    documentation: parameter.description,
                    mapping: mapped,
                    isEnum: false,
                )
            )
        }

        var queryGroups: [QueryGroup] = []
        var caseScopes: [String: NameScope] = [:]
        for parameter in parameters where parameter.location == "query" {
            guard let schema = parameter.schema else {
                continue
            }
            referencedSchemas.formUnion(SchemaReferences.names(in: schema))
            let mapped = schemaMapper.map(
                schema,
                named: typeScope.unique(SwiftName.typeName(from: parameter.name)),
            )
            let required = parameter.required == true
            let field = EndpointParameter(
                key: parameter.name,
                name: "",
                type: required ? mapped.type : mapped.type.optionalized,
                required: required,
                documentation: parameter.description,
                mapping: mapped,
                isEnum: !(schema.enumeration ?? []).isEmpty
                    || !(schema.items?.enumeration ?? []).isEmpty,
            )

            let rootName = String(parameter.name.prefix(while: { $0 != "[" }))
            let index: Int
            if let existing = queryGroups.firstIndex(where: { $0.name == rootName }) {
                index = existing
            } else {
                queryGroups.append(
                    QueryGroup(
                        name: rootName,
                        typeName: typeScope.unique(SwiftName.typeName(from: rootName)),
                    )
                )
                index = queryGroups.count - 1
            }

            if parameter.name.contains("[") {
                let keyName = String(parameter.name.dropFirst(rootName.count).dropFirst().dropLast())
                var caseScope = caseScopes[rootName] ?? NameScope(includesBuiltinTypeNames: false)
                let caseName = caseScope.unique(SwiftName.caseName(from: keyName))
                caseScopes[rootName] = caseScope
                queryGroups[index].keys.append(QueryGroupKey(caseName: caseName, parameter: field))
            } else {
                queryGroups[index].plain = field
            }
        }

        // Flatten the groups into the parameters used by `request` and name the
        // access expressions, e.g. `parameters.fields[.actors]`.
        var queryParameters: [EndpointParameter] = []
        var plainParameters: [EndpointParameter] = []
        for index in queryGroups.indices {
            let propertyName = propertyScope.unique(SwiftName.propertyName(from: queryGroups[index].name))
            queryGroups[index].propertyName = propertyName
            guard queryGroups[index].hasKeys else {
                if var plain = queryGroups[index].plain {
                    plain.name = propertyName
                    plain.access = "parameters.\(SwiftName.escaped(propertyName))"
                    plainParameters.append(plain)
                    queryParameters.append(plain)
                }
                continue
            }
            if var plain = queryGroups[index].plain {
                plain.name = propertyName
                plain.access = "parameters.\(SwiftName.escaped(propertyName))[]"
                queryParameters.append(plain)
            }
            for keyIndex in queryGroups[index].keys.indices {
                let caseName = SwiftName.escaped(queryGroups[index].keys[keyIndex].caseName)
                queryGroups[index].keys[keyIndex].parameter.access =
                    "parameters.\(SwiftName.escaped(propertyName))[.\(caseName)]"
                queryParameters.append(queryGroups[index].keys[keyIndex].parameter)
            }
        }

        var body: EndpointParameter?
        if let requestBody = operation.requestBody,
            let media = requestBody.content.first(where: { $0.key == "application/json" })
                ?? requestBody.content.first,
            let schema = media.value.schema
        {
            referencedSchemas.formUnion(SchemaReferences.names(in: schema))
            let mapped = schemaMapper.map(schema, named: typeScope.unique("Body"))
            let required = requestBody.required == true
            body = EndpointParameter(
                key: "body",
                name: "body",
                type: required ? mapped.type : mapped.type.optionalized,
                required: required,
                documentation: requestBody.description,
                mapping: mapped,
                isEnum: false,
            )
        }

        var parameterDeclarations: [DeclSyntax] = []
        for parameter in pathParameters {
            guard let mapping = parameter.mapping else { continue }
            extensions += extensionDeclarations(for: mapping.hoisted, under: name)
        }
        for parameter in queryParameters + [body].compactMap({ $0 }) {
            guard let mapping = parameter.mapping else { continue }
            if let declaration = mapping.declaration {
                parameterDeclarations.append(declaration)
            }
            if let declarationName = mapping.declarationName, !mapping.nested.isEmpty {
                extensions += extensionDeclarations(
                    for: mapping.nested,
                    under: "\(name).Parameters.\(declarationName)",
                )
            }
        }

        let response = responseMapping(operation: operation, name: name)
        referencedSchemas.formUnion(response.referencedSchemas)
        extraDeclarations += response.declarations
        extensions += response.extensions

        let parametersDeclaration =
            parameterDeclarations.isEmpty && queryParameters.isEmpty && body == nil
            ? nil
            : parametersStruct(
                fields: plainParameters,
                groups: queryGroups.filter(\.hasKeys),
                body: body,
                declarations: parameterDeclarations,
            )
        let parametersRequired =
            queryParameters.contains { !$0.type.isOptional }
            || (body.map { !$0.type.isOptional } ?? false)

        let endpoint = endpointDeclaration(
            name: name,
            path: path,
            pathParameters: pathParameters,
            hasParameters: parametersDeclaration != nil,
            parametersRequired: parametersRequired,
            method: method,
            queryParameters: queryParameters,
            body: body,
            responseType: response.typeText,
            responseCases: response.cases,
            responses: response.responses,
            errorType: response.errorType,
            usesDecoder: response.usesDecoder,
            documentation: operation.description ?? operation.summary,
            parametersDeclaration: parametersDeclaration,
        )

        var declarations: [DeclSyntax] = [DeclSyntax(endpoint)]
        declarations += extraDeclarations
        declarations += extensions
        declarations += queryGroups.filter(\.hasKeys).flatMap {
            relationKeyExtensions($0, endpointName: name)
        }

        return EndpointMapping(declarations: declarations, referencedSchemas: referencedSchemas)
    }

    // MARK: - Endpoint declaration

    private func endpointDeclaration(
        name: String,
        path: String,
        pathParameters: [EndpointParameter],
        hasParameters: Bool,
        parametersRequired: Bool,
        method: HTTPMethod,
        queryParameters: [EndpointParameter],
        body: EndpointParameter?,
        responseType: String,
        responseCases: [(status: String, action: String)],
        responses: [(status: String, description: String)],
        errorType: String?,
        usesDecoder: Bool,
        documentation: String?,
        parametersDeclaration: DeclSyntax?,
    ) -> StructDeclSyntax {
        var members: [DeclSyntax] = []
        members.append(DeclSyntax("public typealias Response = \(raw: responseType)"))
        members.append(pathProperty(path: path, pathParameters: pathParameters))

        for parameter in pathParameters {
            members.append(DeclSyntax(parameterProperty(parameter)))
        }

        if hasParameters {
            members.append(
                DeclSyntax(
                    VariableDeclSyntax(
                        modifiers: [.publicModifier],
                        bindingSpecifier: .keyword(.var),
                        bindings: PatternBindingListSyntax {
                            PatternBindingSyntax(
                                pattern: IdentifierPatternSyntax(identifier: .identifier("parameters")),
                                typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("Parameters")),
                                initializer: parametersRequired
                                    ? nil
                                    : InitializerClauseSyntax(value: ExprSyntax("Parameters()")),
                            )
                        },
                    )
                )
            )
        } else {
            members.append(DeclSyntax("public typealias Parameters = Never"))
        }

        members.append(
            initializer(
                pathParameters: pathParameters, hasParameters: hasParameters, parametersRequired: parametersRequired, ))
        members.append(requestFunction(method: method, queryParameters: queryParameters, body: body))
        members.append(
            responseFunction(
                responseType: responseType,
                cases: responseCases,
                responses: responses,
                errorType: errorType,
                usesDecoder: usesDecoder,
            )
        )
        if let parametersDeclaration {
            members.append(parametersDeclaration)
        }

        var declaration = StructDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier(SwiftName.escaped(name)),
            inheritanceClause: inheritanceClause(["Endpoint"]),
            memberBlockBuilder: {
                for member in spacedDeclarations(members) {
                    member
                }
            },
        )
        declaration = declaration.with(
            \.leadingTrivia,
            documentationTrivia(documentation) + declaration.leadingTrivia,
        )
        return declaration
    }

    private func pathProperty(path: String, pathParameters: [EndpointParameter]) -> DeclSyntax {
        let names = Dictionary(uniqueKeysWithValues: pathParameters.map { ($0.key, $0.name) })
        let template =
            path
            .split(separator: "/", omittingEmptySubsequences: false)
            .map { component -> String in
                guard component.hasPrefix("{"), component.hasSuffix("}") else {
                    return String(component)
                }
                let key = String(component.dropFirst().dropLast())
                return "\\(" + (names[key] ?? SwiftName.propertyName(from: key)) + ")"
            }
            .joined(separator: "/")
        return DeclSyntax(
            """
            public var path: String {
                return "\(raw: template)"
            }
            """
        )
    }

    private func parameterProperty(_ parameter: EndpointParameter) -> VariableDeclSyntax {
        var declaration = VariableDeclSyntax(
            modifiers: [.publicModifier],
            bindingSpecifier: .keyword(.var),
            bindings: PatternBindingListSyntax {
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier(SwiftName.escaped(parameter.name))),
                    typeAnnotation: TypeAnnotationSyntax(type: parameter.type.syntax),
                )
            },
        )
        declaration = declaration.with(
            \.leadingTrivia,
            documentationTrivia(parameter.documentation) + declaration.leadingTrivia,
        )
        return declaration
    }

    private func initializer(
        pathParameters: [EndpointParameter],
        hasParameters: Bool,
        parametersRequired: Bool,
    ) -> DeclSyntax {
        var arguments = pathParameters.map {
            "\(SwiftName.escaped($0.name)): \($0.type.syntax.description)"
        }
        var assignments = pathParameters.map {
            "self.\(SwiftName.escaped($0.name)) = \(SwiftName.escaped($0.name))"
        }
        if hasParameters {
            arguments.append(
                "parameters: Parameters\(parametersRequired ? "" : " = Parameters()")"
            )
            assignments.append("self.parameters = parameters")
        }

        guard !arguments.isEmpty else {
            return DeclSyntax("public init() {}")
        }
        if arguments.count == 1 {
            return DeclSyntax(
                """
                public init(\(raw: arguments[0])) {
                    \(raw: assignments[0])
                }
                """
            )
        }
        let argumentLines = arguments.enumerated()
            .map { "    \($0.element)\($0.offset == arguments.count - 1 ? "" : ",")" }
            .joined(separator: "\n")
        let assignmentLines = assignments.joined(separator: "\n")
        return DeclSyntax(
            """
            public init(
            \(raw: argumentLines)
            ) {
                \(raw: assignmentLines)
            }
            """
        )
    }

    private func requestFunction(
        method: HTTPMethod,
        queryParameters: [EndpointParameter],
        body: EndpointParameter?,
    ) -> DeclSyntax {
        var lines: [String] = []
        lines.append("public func request(with baseURL: URL) throws -> URLRequest? {")
        lines.append("var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: true)")
        lines.append("components?.path = path")
        if !queryParameters.isEmpty {
            lines.append("components?.queryItems = [")
            for parameter in queryParameters {
                lines.append(
                    "    URLQueryItem(name: \(swiftStringLiteral(parameter.key)), value: \(queryValueExpression(parameter))),"
                )
            }
            lines.append("].filter { $0.value != nil }")
            lines.append("if components?.queryItems?.isEmpty ?? false {")
            lines.append("    components?.queryItems = nil")
            lines.append("}")
        }
        lines.append("var urlRequest = components?.url.map { URLRequest(url: $0) }")
        lines.append("urlRequest?.httpMethod = \(swiftStringLiteral(method.rawValue))")
        if let body {
            let access = "parameters.\(SwiftName.escaped(body.name))"
            if body.type.isOptional {
                lines.append("if let body = \(access) {")
                lines.append("    urlRequest?.httpBody = try JSONEncoder().encode(body)")
                lines.append("    urlRequest?.setValue(\"application/json\", forHTTPHeaderField: \"Content-Type\")")
                lines.append("}")
            } else {
                lines.append("urlRequest?.httpBody = try JSONEncoder().encode(\(access))")
                lines.append("urlRequest?.setValue(\"application/json\", forHTTPHeaderField: \"Content-Type\")")
            }
        }
        lines.append("return urlRequest")
        lines.append("}")
        return DeclSyntax("\(raw: lines.joined(separator: "\n"))")
    }

    private func queryValueExpression(_ parameter: EndpointParameter) -> String {
        let base =
            parameter.access.isEmpty
            ? "parameters.\(SwiftName.escaped(parameter.name))"
            : parameter.access
        let unwrapped = parameter.type.unwrapped

        if case .array(let element) = unwrapped {
            let collection = parameter.required ? base : base + "?"
            if parameter.isEnum {
                return "\(collection).map(\\.rawValue).joined(separator: \",\")"
            }
            if element == .string {
                return "\(collection).joined(separator: \",\")"
            }
            return "\(collection).map { String($0) }.joined(separator: \",\")"
        }

        if parameter.isEnum {
            return parameter.required ? base + ".rawValue" : base + "?.rawValue"
        }
        switch unwrapped {
        case .string:
            return base
        case .integer:
            return parameter.required ? "String(\(base))" : "\(base).map { String($0) }"
        default:
            return parameter.required
                ? "String(describing: \(base))"
                : "\(base).map { String(describing: $0) }"
        }
    }

    private func responseFunction(
        responseType: String,
        cases: [(status: String, action: String)],
        responses: [(status: String, description: String)],
        errorType: String?,
        usesDecoder: Bool,
    ) -> DeclSyntax {
        var groups: [(action: String, statuses: [String])] = []
        for item in cases {
            if let index = groups.firstIndex(where: { $0.action == item.action }) {
                groups[index].statuses.append(item.status)
            } else {
                groups.append((action: item.action, statuses: [item.status]))
            }
        }

        var lines: [String] = []
        lines.append(
            "public static func response(from data: Data, urlResponse: HTTPURLResponse) throws -> Response {"
        )
        if usesDecoder {
            lines.append("let decoder = JSONDecoder()")
        }
        lines.append("switch urlResponse.statusCode {")
        for group in groups {
            lines.append("case \(group.statuses.joined(separator: ", ")):")
            for actionLine in group.action.components(separatedBy: "\n") {
                lines.append("    " + actionLine)
            }
        }
        lines.append("default:")
        if let errorType {
            lines.append("    throw try decoder.decode(\(errorType).self, from: data)")
        } else {
            lines.append("    throw URLError(.badServerResponse)")
        }
        lines.append("}")
        lines.append("}")
        var declaration = DeclSyntax("\(raw: lines.joined(separator: "\n"))")
        declaration = declaration.with(
            \.leadingTrivia,
            responseDocumentation(responses) + declaration.leadingTrivia,
        )
        return declaration
    }

    /// The doc comment listing the description of each response status code.
    private func responseDocumentation(_ responses: [(status: String, description: String)]) -> Trivia {
        var lines: [String] = []
        for response in responses {
            var descriptionLines = response.description
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
            while descriptionLines.first?.isEmpty == true {
                descriptionLines.removeFirst()
            }
            while descriptionLines.last?.isEmpty == true {
                descriptionLines.removeLast()
            }
            guard let first = descriptionLines.first else {
                continue
            }
            lines.append("- \(response.status): \(first)")
            lines.append(contentsOf: descriptionLines.dropFirst().map { $0.isEmpty ? "" : "  \($0)" })
        }
        guard !lines.isEmpty else {
            return Trivia()
        }
        return documentationTrivia(lines.joined(separator: "\n"))
    }

    private func parametersStruct(
        fields: [EndpointParameter],
        groups: [QueryGroup],
        body: EndpointParameter?,
        declarations: [DeclSyntax],
    ) -> DeclSyntax {
        let all = fields + [body].compactMap { $0 }
        var members: [DeclSyntax] = groups.map { group in
            DeclSyntax(
                "public var \(raw: SwiftName.escaped(group.propertyName)): \(raw: group.typeName) = \(raw: group.typeName)()"
            )
        }
        members += all.map { DeclSyntax(parameterProperty($0)) }
        members.append(DeclSyntax(parametersInitializer(all)))
        members += groups.map { queryGroupDeclaration($0) }
        members += declarations

        return DeclSyntax(
            StructDeclSyntax(
                modifiers: [.publicModifier],
                name: .identifier("Parameters"),
                inheritanceClause: inheritanceClause(["Hashable", "Sendable"]),
                memberBlockBuilder: {
                    for member in spacedDeclarations(members) {
                        member
                    }
                },
            )
        )
    }

    private func parametersInitializer(_ parameters: [EndpointParameter]) -> InitializerDeclSyntax {
        let isMultiline = parameters.count > 1
        let arguments = parameters.enumerated().map { index, parameter in
            FunctionParameterSyntax(
                leadingTrivia: isMultiline && index > 0 ? .newlines(1) : nil,
                firstName: .identifier(SwiftName.escaped(parameter.name)),
                type: parameter.type.syntax,
                defaultValue: parameter.type.isOptional
                    ? InitializerClauseSyntax(value: NilLiteralExprSyntax())
                    : nil,
                trailingComma: index == parameters.count - 1 ? nil : .commaToken(),
            )
        }
        return InitializerDeclSyntax(
            modifiers: [.publicModifier],
            signature: FunctionSignatureSyntax(
                parameterClause: FunctionParameterClauseSyntax(
                    leftParen: .leftParenToken(trailingTrivia: isMultiline ? .newlines(1) : Trivia()),
                    parameters: FunctionParameterListSyntax {
                        for argument in arguments {
                            argument
                        }
                    },
                    rightParen: .rightParenToken(leadingTrivia: isMultiline ? .newlines(1) : Trivia()),
                )
            ),
            body: CodeBlockSyntax {
                for parameter in parameters {
                    CodeBlockItemSyntax(
                        "self.\(raw: SwiftName.escaped(parameter.name)) = \(raw: SwiftName.escaped(parameter.name))"
                    )
                }
            },
        )
    }

    /// The struct behind `parameters.fields`, with a keyed subscript for
    /// `fields[actors]` style parameters.
    private func queryGroupDeclaration(_ group: QueryGroup) -> DeclSyntax {
        var members: [DeclSyntax] = []

        if let plain = group.plain {
            let type = plain.type.syntax.description
            let key = swiftStringLiteral(plain.key)
            var lines: [String] = []
            if let documentation = plain.documentation, !documentation.isEmpty {
                lines += documentation.components(separatedBy: "\n").map { "/// \($0)" }
            }
            lines += [
                "public subscript() -> \(type) {",
                "get { self[RelationKey<\(group.typeName), \(type)>(Relation(key: \(key)))] }",
                "set { self[RelationKey<\(group.typeName), \(type)>(Relation(key: \(key)))] = newValue }",
                "}",
            ]
            members.append(DeclSyntax("\(raw: lines.joined(separator: "\n"))"))
        }

        members.append(
            DeclSyntax(
                """
                public subscript<T: Hashable & Sendable>(_ relation: RelationKey<\(raw: group.typeName), T>) -> T {
                    get { values[relation.relation] }
                    set { values[relation.relation] = newValue }
                }
                """
            )
        )
        members.append(DeclSyntax("private var values = RelationValues()"))

        return DeclSyntax(
            StructDeclSyntax(
                modifiers: [.publicModifier],
                name: .identifier(group.typeName),
                inheritanceClause: inheritanceClause(["Hashable", "Sendable"]),
                memberBlockBuilder: {
                    for member in spacedDeclarations(members) {
                        member
                    }
                },
            )
        )
    }

    /// Extensions that declare the bracketed keys of a group, e.g.
    /// `RelationKey<ActorsGetCollection.Parameters.Fields, ...>.actors`.
    private func relationKeyExtensions(_ group: QueryGroup, endpointName: String) -> [DeclSyntax] {
        let groupType = "\(endpointName).Parameters.\(group.typeName)"
        return group.keys.map { key in
            let valueType = typeText(
                key.parameter.type,
                qualifying: key.parameter.mapping?.declarationName,
                with: "\(endpointName).Parameters",
            )
            var lines = ["extension RelationKey where Group == \(groupType) {"]
            if let documentation = key.parameter.documentation, !documentation.isEmpty {
                lines += documentation.components(separatedBy: "\n").map { "/// \($0)" }
            }
            lines += [
                "public static var \(SwiftName.escaped(key.caseName)): RelationKey<\(groupType), \(valueType)> {",
                ".init(Relation(key: \(swiftStringLiteral(key.parameter.key))))",
                "}",
                "}",
            ]
            return DeclSyntax("\(raw: lines.joined(separator: "\n"))")
        }
    }

    /// Renders `type`, qualifying the locally declared `name` with `prefix`.
    private func typeText(_ type: SwiftType, qualifying name: String?, with prefix: String) -> String {
        switch type {
        case .optional(let wrapped):
            return typeText(wrapped, qualifying: name, with: prefix) + "?"
        case .array(let element):
            return "[" + typeText(element, qualifying: name, with: prefix) + "]"
        case .dictionary(let value):
            return "[String: " + typeText(value, qualifying: name, with: prefix) + "]"
        case .reference(let reference):
            if reference == name {
                return "\(prefix).\(SwiftName.escaped(reference))"
            }
            return SwiftName.escaped(reference)
        default:
            return type.syntax.description
        }
    }

    // MARK: - Responses

    private struct ResponseMapping {
        var type: SwiftType?
        var typeText: String
        var cases: [(status: String, action: String)]
        /// The description of each response, in status code order.
        var responses: [(status: String, description: String)]
        var declarations: [DeclSyntax]
        var extensions: [DeclSyntax]
        var referencedSchemas: Set<String>
        var errorType: String?
        var usesDecoder: Bool
    }

    private func responseMapping(operation: OpenAPIDocument.Operation, name: String) -> ResponseMapping {
        let schemas = SchemaReferences.index(of: document)
        let hasErrorResponse = schemas["ErrorResponse"] != nil

        var cases: [(status: String, action: String)] = []
        var responses: [(status: String, description: String)] = []
        var declarations: [DeclSyntax] = []
        var extensions: [DeclSyntax] = []
        var referencedSchemas: Set<String> = []
        var responseType: SwiftType?
        var usesDecoder = false

        for (status, response) in operation.responses.sorted(by: {
            (Int($0.key) ?? .max) < (Int($1.key) ?? .max)
        }) {
            responses.append((status: status, description: response.description))
            let isSuccess = Int(status).map { (200..<300).contains($0) } ?? false
            let contents = response.content ?? [:]
            let content = contents.first(where: { $0.key.contains("json") }) ?? contents.first

            guard let (contentType, mediaType) = content, let schema = mediaType.schema else {
                cases.append((status: status, action: isSuccess ? "return" : "throw URLError(.badServerResponse)"))
                continue
            }

            referencedSchemas.formUnion(SchemaReferences.names(in: schema))
            let mapped = schemaMapper.map(schema, named: "\(name)Response\(status)")
            if let declaration = mapped.declaration {
                declarations.append(declaration)
                if let declarationName = mapped.declarationName, !mapped.nested.isEmpty {
                    extensions += extensionDeclarations(
                        for: mapped.nested,
                        under: declarationName,
                    )
                }
            }

            let typeText = mapped.type.syntax.description
            switch contentType {
            case "text/csv":
                if isSuccess && responseType == nil {
                    responseType = .string
                }
                cases.append(
                    (status: status, action: "return String(data: data, encoding: .utf8) ?? \"\"")
                )
            case "application/a-gzip":
                if isSuccess && responseType == nil {
                    responseType = .data
                }
                cases.append((status: status, action: "return data"))
            default:
                if isSuccess && responseType == nil {
                    responseType = mapped.type
                }
                usesDecoder = true
                if isSuccess {
                    cases.append(
                        (status: status, action: "return try decoder.decode(\(typeText).self, from: data)")
                    )
                } else {
                    cases.append(
                        (status: status, action: "throw try decoder.decode(\(typeText).self, from: data)")
                    )
                }
            }
        }

        let typeText = responseType?.syntax.description ?? "Void"
        // Success responses without content return Void or decode the primary type.
        cases = cases.map { item in
            guard item.action == "return" else { return item }
            if typeText == "Void" {
                return item
            }
            return (status: item.status, action: "return try decoder.decode(\(typeText).self, from: data)")
        }
        if cases.contains(where: { $0.action.contains("decoder.decode") }) {
            usesDecoder = true
        }

        return ResponseMapping(
            type: responseType,
            typeText: typeText,
            cases: cases,
            responses: responses,
            declarations: declarations,
            extensions: extensions,
            referencedSchemas: referencedSchemas,
            errorType: hasErrorResponse ? "ErrorResponse" : nil,
            usesDecoder: usesDecoder || hasErrorResponse,
        )
    }

    // MARK: - Helpers

    private static func mergedParameters(
        pathItem: OpenAPIDocument.PathItem,
        operation: OpenAPIDocument.Operation,
    ) -> [OpenAPIDocument.Parameter] {
        var merged: [OpenAPIDocument.Parameter] = []
        for parameter in (pathItem.parameters ?? []) + (operation.parameters ?? []) {
            if let index = merged.firstIndex(where: {
                $0.name == parameter.name && $0.location == parameter.location
            }) {
                merged[index] = parameter
            } else {
                merged.append(parameter)
            }
        }
        return merged
    }
}

/// A parameter or request body of an endpoint.
private struct EndpointParameter {
    var key: String
    var name: String
    var type: SwiftType
    var required: Bool
    var documentation: String?
    var mapping: SchemaMapping?
    var isEnum: Bool
    /// Expression that reads the value, e.g. `parameters.fields[.actors]`.
    var access: String = ""
}

/// A query parameter root such as `fields`, with the bracketed keys below it.
private struct QueryGroup {
    var name: String
    var typeName: String
    var propertyName: String = ""
    var plain: EndpointParameter?
    var keys: [QueryGroupKey] = []

    var hasKeys: Bool {
        !keys.isEmpty
    }
}

/// A bracketed query parameter such as `fields[actors]` in a ``QueryGroup``.
private struct QueryGroupKey {
    var caseName: String
    var parameter: EndpointParameter
}

// MARK: - Syntax helpers

func inheritanceClause(_ names: [String]) -> InheritanceClauseSyntax {
    InheritanceClauseSyntax(
        inheritedTypes: InheritedTypeListSyntax {
            for name in names {
                InheritedTypeSyntax(type: TypeSyntax(stringLiteral: name))
            }
        }
    )
}

/// A Swift string literal containing `value`.
private func swiftStringLiteral(_ value: String) -> String {
    var escaped = ""
    for character in value {
        switch character {
        case "\\": escaped += "\\\\"
        case "\"": escaped += "\\\""
        case "\n": escaped += "\\n"
        default: escaped.append(character)
        }
    }
    return "\"\(escaped)\""
}
