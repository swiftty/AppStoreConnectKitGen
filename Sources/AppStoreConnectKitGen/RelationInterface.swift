import SwiftSyntax
import SwiftSyntaxBuilder

/// The shared `Relation` key types used by generated query parameters.
///
/// Group structs such as `Fields` declare their keys as members of
/// `RelationKey` constrained to the group:
///
/// ```swift
/// parameters.fields[.actors]
/// ```
public enum RelationInterface: GeneratedSourceFile {
    /// The file name used when writing the interface to a module.
    public static let fileName = "Relation.swift"

    /// The interface belongs to the core module of AppStoreConnectKit.
    public static let module = GeneratedModule.appStoreConnectKitCore

    /// Builds the source file containing `Relation`, `RelationKey` and
    /// `RelationValues`.
    public static func makeSourceFile() -> SwiftSourceFile {
        SwiftSourceFile(
            syntax: SourceFileSyntax {
                relationDeclaration
                relationKeyDeclaration
                relationValuesDeclaration
                DeclSyntax("extension RelationValues: @unchecked Sendable {}")
            }
        )
    }
}

// MARK: - Declarations

extension RelationInterface {
    /// `Relation` is the key of a query parameter, e.g. `fields[actors]`.
    private static var relationDeclaration: StructDeclSyntax {
        StructDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier("Relation"),
            genericParameterClause: GenericParameterClauseSyntax {
                GenericParameterSyntax(name: .identifier("Value"))
            },
            inheritanceClause: inheritanceClause(["Hashable", "Sendable"]),
            memberBlockBuilder: {
                VariableDeclSyntax(
                    modifiers: [.publicModifier],
                    bindingSpecifier: .keyword(.let),
                    bindings: PatternBindingListSyntax {
                        PatternBindingSyntax(
                            pattern: IdentifierPatternSyntax(identifier: .identifier("key")),
                            typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("String")),
                        )
                    },
                )
                InitializerDeclSyntax(
                    modifiers: [.publicModifier],
                    signature: FunctionSignatureSyntax(
                        parameterClause: FunctionParameterClauseSyntax {
                            FunctionParameterSyntax(
                                firstName: .identifier("key"),
                                type: TypeSyntax("String"),
                            )
                        }
                    ),
                    body: CodeBlockSyntax {
                        CodeBlockItemSyntax("self.key = key")
                    },
                )
                FunctionDeclSyntax(
                    modifiers: [.publicModifier],
                    name: .identifier("hash"),
                    signature: FunctionSignatureSyntax(
                        parameterClause: FunctionParameterClauseSyntax {
                            FunctionParameterSyntax(
                                firstName: .identifier("into"),
                                secondName: .identifier("hasher"),
                                type: TypeSyntax("inout Hasher"),
                            )
                        }
                    ),
                    body: CodeBlockSyntax {
                        CodeBlockItemSyntax("hasher.combine(key)")
                    },
                )
            },
        )
    }

    /// `RelationKey` scopes a ``Relation`` to the group that declares it, so
    /// different groups can use the same key name.
    private static var relationKeyDeclaration: StructDeclSyntax {
        StructDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier("RelationKey"),
            genericParameterClause: GenericParameterClauseSyntax {
                GenericParameterSyntax(
                    name: .identifier("Group"),
                    colon: .colonToken(),
                    inheritedType: TypeSyntax("Hashable"),
                )
                GenericParameterSyntax(
                    name: .identifier("Value"),
                    colon: .colonToken(),
                    inheritedType: TypeSyntax("Hashable"),
                )
            },
            inheritanceClause: inheritanceClause(["Hashable", "Sendable"]),
            memberBlockBuilder: {
                VariableDeclSyntax(
                    modifiers: [.publicModifier],
                    bindingSpecifier: .keyword(.let),
                    bindings: PatternBindingListSyntax {
                        PatternBindingSyntax(
                            pattern: IdentifierPatternSyntax(identifier: .identifier("relation")),
                            typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("Relation<Value>")),
                        )
                    },
                )
                InitializerDeclSyntax(
                    modifiers: [.publicModifier],
                    signature: FunctionSignatureSyntax(
                        parameterClause: FunctionParameterClauseSyntax {
                            FunctionParameterSyntax(
                                firstName: .identifier("_"),
                                secondName: .identifier("relation"),
                                type: TypeSyntax("Relation<Value>"),
                            )
                        }
                    ),
                    body: CodeBlockSyntax {
                        CodeBlockItemSyntax("self.relation = relation")
                    },
                )
            },
        )
    }

    /// `RelationValues` stores the values of a query parameter group. It is
    /// `@unchecked Sendable` because values are only written through the
    /// `Sendable`-constrained subscript below.
    private static var relationValuesDeclaration: StructDeclSyntax {
        StructDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier("RelationValues"),
            inheritanceClause: inheritanceClause(["Hashable"]),
            memberBlockBuilder: {
                VariableDeclSyntax(
                    modifiers: [DeclModifierSyntax(name: .keyword(.private))],
                    bindingSpecifier: .keyword(.var),
                    bindings: PatternBindingListSyntax {
                        PatternBindingSyntax(
                            pattern: IdentifierPatternSyntax(identifier: .identifier("values")),
                            typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("[AnyHashable: AnyHashable]")),
                            initializer: InitializerClauseSyntax(value: ExprSyntax("[:]")),
                        )
                    },
                )

                InitializerDeclSyntax(
                    modifiers: [.publicModifier],
                    signature: FunctionSignatureSyntax(
                        parameterClause: FunctionParameterClauseSyntax {}
                    ),
                    body: CodeBlockSyntax {},
                )

                DeclSyntax(
                    """
                    public subscript<T: Hashable & Sendable>(_ relation: Relation<T>) -> T {
                        get { values[relation]?.base as! T }
                        set { values[relation] = AnyHashable(newValue) }
                    }
                    """
                )
            },
        )
    }
}
