import Foundation
package import OpenAPISchema
public import SwiftSyntax
import SwiftSyntaxBuilder

/// The Swift type a schema maps to and the declaration that defines it.
package struct SchemaMapping {
    /// The Swift type that refers to the mapped schema.
    package var type: SwiftType
    /// The declaration that defines the mapped type, if one is needed.
    package var declaration: DeclSyntax?
    /// The name of ``declaration``, when it differs from the requested name
    /// the mapping has to be completed with a typealias.
    package var declarationName: String?
    /// A fixed value of the mapped type, when the schema defines exactly one.
    package var defaultValue: ExprSyntax?
    /// Declarations nested below ``declarationName``, rendered as extensions.
    package var nested: [NestedDeclaration] = []

    /// The declarations of this mapping as entries relative to its root type:
    /// the main declaration at `[declarationName]` followed by ``nested``.
    var hoisted: [NestedDeclaration] {
        guard let declarationName else {
            return []
        }
        var result: [NestedDeclaration] = []
        if let declaration {
            result.append(NestedDeclaration(path: [declarationName], declaration: declaration))
        }
        for nested in nested {
            result.append(
                NestedDeclaration(path: [declarationName] + nested.path, declaration: nested.declaration)
            )
        }
        return result
    }
}

/// A declaration nested inside another type, hoisted into an extension.
package struct NestedDeclaration {
    /// The type path below the root type, e.g. `["Attributes", "State"]` for
    /// `State` nested in `Attributes` nested in the root.
    package var path: [String]
    package var declaration: DeclSyntax
}

/// Maps OpenAPI schema objects to Swift types and declarations.
///
/// Component schemas become named declarations (structs, enums or
/// raw-representable wrappers); inline object, enum and `oneOf` schemas become
/// nested declarations inside their parent. References are never inlined:
/// they map to the referenced component's type name.
package struct SchemaMapper {
    /// The document's component schemas, indexed by name.
    private let schemas: [String: OpenAPIDocument.Schema]

    package init(document: OpenAPIDocument) {
        var schemas: [String: OpenAPIDocument.Schema] = [:]
        for (name, schema) in document.components?.schemas ?? [:] {
            schemas[name] = schema
        }
        self.schemas = schemas
    }

    // MARK: - Mapping

    /// Maps `schema` to a Swift type, naming any declaration it creates `name`.
    ///
    /// - Parameter isRoot: Whether the mapping is the document-level
    ///   declaration of a component schema. Array elements and dictionary
    ///   values of a root schema get a distinct name so they cannot collide
    ///   with the typealias that is emitted for the root.
    package func map(
        _ schema: OpenAPIDocument.Schema,
        named name: String,
        isRoot: Bool = false,
        documentation: String? = nil,
    ) -> SchemaMapping {
        var mapping = structuralMapping(
            schema,
            named: name,
            isRoot: isRoot,
            documentation: documentation ?? schema.description,
        )
        if schema.nullable == true {
            mapping.type = mapping.type.optionalized
        }
        return mapping
    }

    private func structuralMapping(
        _ schema: OpenAPIDocument.Schema,
        named name: String,
        isRoot: Bool,
        documentation: String?,
    ) -> SchemaMapping {
        if let reference = schema.ref, let target = Self.schemaName(from: reference) {
            return SchemaMapping(type: .reference(target), declaration: nil, declarationName: nil)
        }

        if let allOf = schema.allOf, !allOf.isEmpty {
            if let merged = mergedObject(schema, visited: []) {
                return structMapping(
                    properties: merged.properties,
                    required: merged.required,
                    named: name,
                    documentation: documentation,
                )
            }
            return map(allOf[0], named: name, isRoot: isRoot, documentation: documentation)
        }

        // A schema with properties is a struct even when it also carries a
        // oneOf/anyOf refinement: the members only narrow the object.
        if let properties = schema.properties, !properties.isEmpty {
            return structMapping(
                properties: properties,
                required: Set(schema.required ?? []),
                named: name,
                documentation: documentation,
            )
        }

        if let oneOf = schema.oneOf, !oneOf.isEmpty {
            return oneOfMapping(members: oneOf, named: name, documentation: documentation)
        }

        if let anyOf = schema.anyOf, !anyOf.isEmpty {
            if anyOf.count == 1 {
                return map(anyOf[0], named: name, isRoot: isRoot, documentation: documentation)
            }
            return oneOfMapping(members: anyOf, named: name, documentation: documentation)
        }

        if let values = schema.enumeration, !values.isEmpty {
            return enumMapping(values: values, named: name, documentation: documentation)
        }

        if schema.type == "object" || schema.type == nil {
            if let additionalProperties = schema.additionalProperties {
                let nestedName = isRoot ? name + "Value" : name
                let value = map(additionalProperties, named: nestedName)
                return SchemaMapping(
                    type: .dictionary(value.type),
                    declaration: value.declaration,
                    declarationName: value.declarationName,
                    nested: value.nested,
                )
            }
        }

        if schema.type == "array" || schema.items != nil {
            guard let items = schema.items else {
                return SchemaMapping(type: .array(.any), declaration: nil, declarationName: nil)
            }
            let nestedName = isRoot ? name + "Element" : name
            let element = map(items, named: nestedName)
            return SchemaMapping(
                type: .array(element.type),
                declaration: element.declaration,
                declarationName: element.declarationName,
                nested: element.nested,
            )
        }

        switch schema.type {
        case "string":
            switch schema.format {
            case "uri":
                return SchemaMapping(type: .url, declaration: nil, declarationName: nil)
            case "uri-reference":
                return SchemaMapping(type: .link, declaration: nil, declarationName: nil)
            case "binary":
                return SchemaMapping(type: .data, declaration: nil, declarationName: nil)
            default:
                return SchemaMapping(type: .string, declaration: nil, declarationName: nil)
            }
        case "integer":
            return SchemaMapping(type: .integer, declaration: nil, declarationName: nil)
        case "number":
            return SchemaMapping(type: .number, declaration: nil, declarationName: nil)
        case "boolean":
            return SchemaMapping(type: .boolean, declaration: nil, declarationName: nil)
        default:
            return SchemaMapping(type: .any, declaration: nil, declarationName: nil)
        }
    }

    // MARK: - Objects

    /// Conformances added for specific component schemas.
    ///
    /// `ErrorResponse` is thrown by generated endpoints, so it has to conform
    /// to `Error`.
    private static let extraConformances: [String: [String]] = [
        "ErrorResponse": ["Error"]
    ]

    private static func conformances(for name: String) -> [String] {
        (extraConformances[name] ?? []) + ["Hashable", "Codable", "Sendable"]
    }

    private func structMapping(
        properties: KeyValuePairs<String, OpenAPIDocument.Schema>,
        required: Set<String>,
        named name: String,
        documentation: String?,
    ) -> SchemaMapping {
        structMapping(
            properties: properties.map { (key: $0.key, schema: $0.value) },
            required: required,
            named: name,
            documentation: documentation,
        )
    }

    private func structMapping(
        properties: [(key: String, schema: OpenAPIDocument.Schema)],
        required: Set<String>,
        named name: String,
        documentation: String?,
    ) -> SchemaMapping {
        var scope = NameScope(reserved: [name])
        var members: [StructProperty] = []
        var nested: [NestedDeclaration] = []
        for property in properties {
            let propertyName = SwiftName.propertyName(from: property.key)
            let typeName = scope.unique(SwiftName.typeName(from: property.key))
            let mapped = map(property.schema, named: typeName)
            var type = mapped.type
            if !required.contains(property.key) {
                type = type.optionalized
            }
            members.append(
                StructProperty(
                    key: property.key,
                    name: propertyName,
                    type: type,
                    documentation: property.schema.description,
                    deprecated: property.schema.deprecated == true,
                    defaultValue: property.key == "type" && !type.isOptional ? mapped.defaultValue : nil,
                    mapping: mapped,
                )
            )
            nested.append(contentsOf: mapped.hoisted)
        }

        let declaration = structDeclaration(name: name, properties: members, documentation: documentation)
        return SchemaMapping(
            type: .reference(name),
            declaration: DeclSyntax(declaration),
            declarationName: name,
            nested: nested,
        )
    }

    /// The fixed value of a property, when its schema defines exactly one.
    ///
    /// Resource `type` properties are single-case enums, so their value is
    /// known and can be used as the property's default.
    /// Merges an `allOf` schema into a single object.
    ///
    /// References are resolved and nested `allOf`s are flattened. When two
    /// members declare the same property, the first definition wins. Returns
    /// nil when a member cannot be interpreted as an object, in which case the
    /// caller falls back to the first member.
    private func mergedObject(
        _ schema: OpenAPIDocument.Schema,
        visited: Set<String>,
    ) -> MergedObject? {
        if let reference = schema.ref, let target = Self.schemaName(from: reference) {
            guard !visited.contains(target), let referenced = schemas[target] else {
                return nil
            }
            return mergedObject(referenced, visited: visited.union([target]))
        }

        var merged = MergedObject(properties: [], required: Set(schema.required ?? []))
        var isObject = schema.type == "object"
        if let properties = schema.properties {
            isObject = true
            merged.properties = properties.map { (key: $0.key, schema: $0.value) }
        }
        if let allOf = schema.allOf {
            for member in allOf {
                guard let object = mergedObject(member, visited: visited) else {
                    return nil
                }
                merged.required.formUnion(object.required)
                for property in object.properties
                where !merged.properties.contains(where: { $0.key == property.key }) {
                    merged.properties.append(property)
                }
            }
        }
        guard isObject || !merged.properties.isEmpty else {
            return nil
        }
        return merged
    }

    // MARK: - Enums

    private func enumMapping(values: [String], named name: String, documentation: String?) -> SchemaMapping {
        var seen: Set<String> = []
        let unique = values.filter { seen.insert($0).inserted }
        let declaration: DeclSyntax
        var defaultValue: ExprSyntax?
        if unique.count == 1 {
            declaration = DeclSyntax(
                fixedEnumDeclaration(name: name, rawValue: unique[0], documentation: documentation)
            )
            defaultValue = ExprSyntax(
                MemberAccessExprSyntax(
                    name: .identifier(SwiftName.escaped(SwiftName.caseName(from: unique[0])))
                )
            )
        } else {
            declaration = DeclSyntax(
                rawRepresentableStructDeclaration(name: name, rawValues: unique, documentation: documentation)
            )
        }
        return SchemaMapping(
            type: .reference(name),
            declaration: declaration,
            declarationName: name,
            defaultValue: defaultValue,
        )
    }

    // MARK: - oneOf / anyOf

    private func oneOfMapping(
        members: [OpenAPIDocument.Schema],
        named name: String,
        documentation: String?,
    ) -> SchemaMapping {
        var nameScope = NameScope(reserved: [name])
        var caseScope = NameScope(includesBuiltinTypeNames: false)
        var usedTypes: Set<SwiftType> = []
        var variants: [Variant] = []
        var nested: [NestedDeclaration] = []

        for (index, member) in members.enumerated() {
            let baseName = variantBaseName(for: member, index: index)
            let mapped = map(member, named: nameScope.unique(baseName))
            guard usedTypes.insert(mapped.type).inserted else {
                continue
            }
            variants.append(
                Variant(
                    caseName: caseScope.unique(mapped.type.caseName),
                    type: mapped.type,
                    documentation: member.description,
                )
            )
            nested.append(contentsOf: mapped.hoisted)
        }

        guard !variants.isEmpty else {
            return SchemaMapping(type: .any, declaration: nil, declarationName: nil)
        }

        let declaration = oneOfEnumDeclaration(name: name, variants: variants, documentation: documentation)
        return SchemaMapping(
            type: .reference(name),
            declaration: DeclSyntax(declaration),
            declarationName: name,
            nested: nested,
        )
    }

    private func variantBaseName(for schema: OpenAPIDocument.Schema, index: Int) -> String {
        if let title = schema.title, !title.isEmpty {
            return SwiftName.typeName(from: title)
        }
        if let reference = schema.ref, let target = Self.schemaName(from: reference) {
            return target
        }
        if schema.type == "object" || schema.properties != nil {
            return "Object"
        }
        if schema.type == "array" || schema.items != nil {
            return "Values"
        }
        if schema.enumeration != nil {
            return "Value"
        }
        switch schema.type {
        case "string": return "String"
        case "integer": return "Integer"
        case "number": return "Number"
        case "boolean": return "Boolean"
        default: return "Value\(index + 1)"
        }
    }

    // MARK: - References

    private static let schemaReferencePrefix = "#/components/schemas/"

    /// The schema name referenced by `reference`, e.g. `#/components/schemas/App` -> `App`.
    static func schemaName(from reference: String) -> String? {
        guard reference.hasPrefix(schemaReferencePrefix) else {
            return nil
        }
        return String(reference.dropFirst(schemaReferencePrefix.count))
    }
}

// MARK: - Declarations

extension SchemaMapper {
    private func structDeclaration(
        name: String,
        properties: [StructProperty],
        documentation: String?,
    ) -> StructDeclSyntax {
        var members: [DeclSyntax] = properties.map { DeclSyntax(propertyDeclaration($0)) }
        if !properties.isEmpty {
            members.append(DeclSyntax(initializerDeclaration(properties: properties)))
            members.append(DeclSyntax(codingKeysDeclaration(properties: properties)))
        }

        var declaration = StructDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier(SwiftName.escaped(name)),
            inheritanceClause: inheritance(Self.conformances(for: name)),
            memberBlockBuilder: {
                for member in Self.spaced(members) {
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

    /// Separates declarations with a blank line, like hand-written Swift.
    private static func spaced(_ declarations: [DeclSyntax]) -> [DeclSyntax] {
        spacedDeclarations(declarations)
    }

    private func propertyDeclaration(_ property: StructProperty) -> VariableDeclSyntax {
        var declaration = VariableDeclSyntax(
            modifiers: [.publicModifier],
            bindingSpecifier: .keyword(.var),
            bindings: PatternBindingListSyntax {
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier(SwiftName.escaped(property.name))),
                    typeAnnotation: TypeAnnotationSyntax(type: property.type.syntax),
                    initializer: property.defaultValue.map { InitializerClauseSyntax(value: $0) },
                )
            },
        )
        if property.deprecated {
            declaration.attributes = AttributeListSyntax {
                AttributeSyntax("@available(*, deprecated)")
            }
            declaration.modifiers = [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(1)))
            ]
        }
        declaration = declaration.with(
            \.leadingTrivia,
            documentationTrivia(property.documentation) + declaration.leadingTrivia,
        )
        return declaration
    }

    private func initializerDeclaration(properties: [StructProperty]) -> InitializerDeclSyntax {
        let isMultiline = properties.count > 1
        let parameters = properties.enumerated().map { index, property in
            let isReserved = SwiftName.reserved.contains(property.name)
            return FunctionParameterSyntax(
                leadingTrivia: isMultiline && index > 0 ? .newlines(1) : nil,
                firstName: .identifier(isReserved ? property.name : SwiftName.escaped(property.name)),
                secondName: isReserved ? .identifier("_\(property.name)") : nil,
                type: property.type.syntax,
                defaultValue: property.type.isOptional
                    ? InitializerClauseSyntax(value: NilLiteralExprSyntax())
                    : property.defaultValue.map { InitializerClauseSyntax(value: $0) },
                trailingComma: index == properties.count - 1 ? nil : .commaToken(),
            )
        }

        return InitializerDeclSyntax(
            modifiers: [.publicModifier],
            signature: FunctionSignatureSyntax(
                parameterClause: FunctionParameterClauseSyntax(
                    leftParen: .leftParenToken(trailingTrivia: isMultiline ? .newlines(1) : Trivia()),
                    parameters: FunctionParameterListSyntax {
                        for parameter in parameters {
                            parameter
                        }
                    },
                    rightParen: .rightParenToken(leadingTrivia: isMultiline ? .newlines(1) : Trivia()),
                )
            ),
            body: CodeBlockSyntax {
                for property in properties {
                    let parameter =
                        SwiftName.reserved.contains(property.name)
                        ? "_\(property.name)"
                        : SwiftName.escaped(property.name)
                    CodeBlockItemSyntax(
                        "self.\(raw: SwiftName.escaped(property.name)) = \(raw: parameter)"
                    )
                }
            },
        )
    }

    private func codingKeysDeclaration(properties: [StructProperty]) -> EnumDeclSyntax {
        EnumDeclSyntax(
            modifiers: [DeclModifierSyntax(name: .keyword(.private))],
            name: .identifier("CodingKeys"),
            inheritanceClause: inheritance(["String", "CodingKey"]),
            memberBlockBuilder: {
                for property in properties {
                    EnumCaseDeclSyntax {
                        EnumCaseElementSyntax(
                            name: .identifier(SwiftName.escaped(property.name)),
                            rawValue: property.name == property.key
                                ? nil
                                : InitializerClauseSyntax(value: StringLiteralExprSyntax(content: property.key)),
                        )
                    }
                }
            },
        )
    }

    private func fixedEnumDeclaration(
        name: String,
        rawValue: String,
        documentation: String?,
    ) -> EnumDeclSyntax {
        let caseName = SwiftName.caseName(from: rawValue)
        var declaration = EnumDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier(SwiftName.escaped(name)),
            inheritanceClause: inheritance(["String", "Hashable", "Codable", "Sendable"]),
            memberBlockBuilder: {
                EnumCaseDeclSyntax {
                    EnumCaseElementSyntax(
                        name: .identifier(SwiftName.escaped(caseName)),
                        rawValue: caseName == rawValue
                            ? nil
                            : InitializerClauseSyntax(value: StringLiteralExprSyntax(content: rawValue)),
                    )
                }
            },
        )
        declaration = declaration.with(
            \.leadingTrivia,
            documentationTrivia(documentation) + declaration.leadingTrivia,
        )
        return declaration
    }

    private func rawRepresentableStructDeclaration(
        name: String,
        rawValues: [String],
        documentation: String?,
    ) -> StructDeclSyntax {
        var scope = NameScope(includesBuiltinTypeNames: false)
        let cases = rawValues.map { (rawValue: $0, name: scope.unique(SwiftName.caseName(from: $0))) }

        var declaration = StructDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier(SwiftName.escaped(name)),
            inheritanceClause: inheritance([
                "Hashable", "Codable", "RawRepresentable", "CustomStringConvertible", "Sendable",
            ]),
            memberBlockBuilder: {
                for enumCase in cases {
                    VariableDeclSyntax(
                        modifiers: [.publicModifier, .staticModifier],
                        bindingSpecifier: .keyword(.var),
                        bindings: PatternBindingListSyntax {
                            PatternBindingSyntax(
                                pattern: IdentifierPatternSyntax(
                                    identifier: .identifier(SwiftName.escaped(enumCase.name))
                                ),
                                typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("Self")),
                                accessorBlock: AccessorBlockSyntax(
                                    accessors: .getter(
                                        CodeBlockItemListSyntax {
                                            ExprSyntax(
                                                FunctionCallExprSyntax(
                                                    calledExpression: DeclReferenceExprSyntax(
                                                        baseName: .keyword(.Self)),
                                                    leftParen: .leftParenToken(),
                                                    arguments: LabeledExprListSyntax {
                                                        LabeledExprSyntax(
                                                            label: "rawValue",
                                                            expression: StringLiteralExprSyntax(
                                                                content: enumCase.rawValue
                                                            ),
                                                        )
                                                    },
                                                    rightParen: .rightParenToken(),
                                                )
                                            )
                                        }
                                    )
                                ),
                            )
                        },
                    )
                }

                VariableDeclSyntax(
                    modifiers: [.publicModifier],
                    bindingSpecifier: .keyword(.var),
                    bindings: PatternBindingListSyntax {
                        PatternBindingSyntax(
                            pattern: IdentifierPatternSyntax(identifier: .identifier("description")),
                            typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("String")),
                            accessorBlock: AccessorBlockSyntax(
                                accessors: .getter(
                                    CodeBlockItemListSyntax {
                                        CodeBlockItemSyntax("return rawValue")
                                    }
                                )
                            ),
                        )
                    },
                )

                VariableDeclSyntax(
                    modifiers: [.publicModifier],
                    bindingSpecifier: .keyword(.var),
                    bindings: PatternBindingListSyntax {
                        PatternBindingSyntax(
                            pattern: IdentifierPatternSyntax(identifier: .identifier("rawValue")),
                            typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("String")),
                        )
                    },
                )

                InitializerDeclSyntax(
                    modifiers: [.publicModifier],
                    signature: FunctionSignatureSyntax(
                        parameterClause: FunctionParameterClauseSyntax {
                            FunctionParameterSyntax(
                                firstName: .identifier("rawValue"),
                                type: TypeSyntax("String"),
                            )
                        }
                    ),
                    body: CodeBlockSyntax {
                        CodeBlockItemSyntax("self.rawValue = rawValue")
                    },
                )
            },
        )
        declaration = declaration.with(
            \.leadingTrivia,
            documentationTrivia(documentation) + declaration.leadingTrivia,
        )
        return declaration
    }

    private func oneOfEnumDeclaration(
        name: String,
        variants: [Variant],
        documentation: String?,
    ) -> EnumDeclSyntax {
        var members: [DeclSyntax] = variants.map { variant in
            var declaration = DeclSyntax(
                EnumCaseDeclSyntax {
                    EnumCaseElementSyntax(
                        name: .identifier(SwiftName.escaped(variant.caseName)),
                        parameterClause: EnumCaseParameterClauseSyntax(
                            parameters: EnumCaseParameterListSyntax {
                                EnumCaseParameterSyntax(type: variant.type.syntax)
                            }
                        ),
                    )
                }
            )
            declaration = declaration.with(
                \.leadingTrivia,
                documentationTrivia(variant.documentation) + declaration.leadingTrivia,
            )
            return declaration
        }
        members.append(decoderInitializer(variants: variants))
        members.append(encoderFunction(variants: variants))

        var declaration = EnumDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier(SwiftName.escaped(name)),
            inheritanceClause: inheritance(["Hashable", "Codable", "Sendable"]),
            memberBlockBuilder: {
                for member in Self.spaced(members) {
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

    private func decoderInitializer(variants: [Variant]) -> DeclSyntax {
        var lines = [
            "public init(from decoder: any Decoder) throws {",
            "self = try {",
            "var lastError: any Error!",
        ]
        for variant in variants {
            lines += [
                "do {",
                "return .\(SwiftName.escaped(variant.caseName))(try \(variant.type.syntax.description)(from: decoder))",
                "} catch {",
                "lastError = error",
                "}",
            ]
        }
        lines += [
            "throw lastError",
            "}()",
            "}",
        ]
        return DeclSyntax("\(raw: lines.joined(separator: "\n"))")
    }

    private func encoderFunction(variants: [Variant]) -> DeclSyntax {
        var lines = [
            "public func encode(to encoder: any Encoder) throws {",
            "switch self {",
        ]
        for variant in variants {
            lines += [
                "case .\(SwiftName.escaped(variant.caseName))(let value):",
                "try value.encode(to: encoder)",
            ]
        }
        lines += [
            "}",
            "}",
        ]
        return DeclSyntax("\(raw: lines.joined(separator: "\n"))")
    }

    private func inheritance(_ names: [String]) -> InheritanceClauseSyntax {
        InheritanceClauseSyntax(
            inheritedTypes: InheritedTypeListSyntax {
                for name in names {
                    InheritedTypeSyntax(type: TypeSyntax(stringLiteral: name))
                }
            }
        )
    }
}

/// The doc comment lines of `documentation`, e.g. `/// A resource.`.
func documentationTrivia(_ documentation: String?) -> Trivia {
    guard let documentation, !documentation.isEmpty else {
        return Trivia()
    }
    return
        documentation
        .components(separatedBy: "\n")
        .reduce(Trivia()) { result, line in
            result
                + .docLineComment(line.isEmpty ? "///" : "/// \(line)")
                + .newlines(1)
        }
}

// MARK: - Supporting types

/// Separates declarations with a blank line, like hand-written Swift.
func spacedDeclarations(_ declarations: [DeclSyntax]) -> [DeclSyntax] {
    declarations.enumerated().map { index, declaration in
        index == 0
            ? declaration
            : declaration.with(\.leadingTrivia, .newlines(2) + declaration.leadingTrivia)
    }
}

/// Hands out unique declaration names inside one member block.
struct NameScope {
    /// Type names that must not be shadowed by a nested declaration.
    private static let builtinTypeNames: Set<String> = [
        "Any", "Array", "Bool", "Data", "Date", "Dictionary", "Double", "Error",
        "Int", "Never", "Optional", "Result", "Self", "Set", "String", "Task",
        "URL", "Void",
    ]

    private var used: Set<String>

    init(reserved: [String] = [], includesBuiltinTypeNames: Bool = true) {
        used = Set(reserved)
        if includesBuiltinTypeNames {
            used.formUnion(Self.builtinTypeNames)
        }
    }

    mutating func unique(_ base: String) -> String {
        guard used.contains(base) else {
            used.insert(base)
            return base
        }
        let preferred = base + "Value"
        guard used.contains(preferred) else {
            used.insert(preferred)
            return preferred
        }
        var index = 2
        while used.contains("\(base)\(index)") {
            index += 1
        }
        let name = "\(base)\(index)"
        used.insert(name)
        return name
    }
}

/// A stored property of a generated struct and how its type was mapped.
private struct StructProperty {
    var key: String
    var name: String
    var type: SwiftType
    var documentation: String?
    var deprecated: Bool
    /// A fixed value the schema defines for the property, e.g. `.apps`.
    var defaultValue: ExprSyntax?
    var mapping: SchemaMapping
}

/// A `oneOf` / `anyOf` variant of a generated enum.
private struct Variant {
    var caseName: String
    var type: SwiftType
    /// The doc comment of the case, taken from the member schema's description.
    var documentation: String?
}

/// The properties and required keys of a merged `allOf` object.
private struct MergedObject {
    var properties: [(key: String, schema: OpenAPIDocument.Schema)]
    var required: Set<String>
}
