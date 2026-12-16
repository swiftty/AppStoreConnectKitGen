import SwiftSyntax
import SwiftSyntaxBuilder

/// The `Cursor` endpoint wrapper that generated API clients use.
///
/// Like ``EndpointInterface``, this is runtime support code that is emitted
/// alongside generated endpoints, so it is built as a swift-syntax tree and
/// rendered on demand.
public enum CursorInterface: GeneratedSourceFile {
    /// The file name used when writing the interface to a module.
    public static let fileName = "Cursor.swift"

    /// The interface belongs to the core module of AppStoreConnectKit.
    public static let module = GeneratedModule.appStoreConnectKitCore

    /// Builds the source file containing the `Cursor` struct.
    public static func makeSourceFile() -> SwiftSourceFile {
        SwiftSourceFile(
            syntax: SourceFileSyntax {
                FoundationImports.foundation
                FoundationImports.foundationNetworking
                cursorDeclaration
            }
        )
    }
}

// MARK: - Declarations

extension CursorInterface {
    private static var cursorDeclaration: StructDeclSyntax {
        StructDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(2)))
            ],
            name: .identifier("Cursor"),
            genericParameterClause: GenericParameterClauseSyntax(
                parameters: GenericParameterListSyntax {
                    GenericParameterSyntax(
                        name: .identifier("E"),
                        colon: .colonToken(),
                        inheritedType: TypeSyntax("Endpoint"),
                    )
                }
            ),
            inheritanceClause: InheritanceClauseSyntax(
                inheritedTypes: InheritedTypeListSyntax {
                    InheritedTypeSyntax(type: TypeSyntax("Endpoint"))
                }
            ),
            memberBlock: MemberBlockSyntax {
                parametersTypealias
                responseTypealias
                pathProperty
                urlProperty
                urlInitializer
                optionalURLInitializer
                requestFunction
                responseFunction
            },
        )
    }

    private static var parametersTypealias: TypeAliasDeclSyntax {
        TypeAliasDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier("Parameters"),
            initializer: TypeInitializerClauseSyntax(value: TypeSyntax("Never")),
        )
    }

    private static var responseTypealias: TypeAliasDeclSyntax {
        TypeAliasDeclSyntax(
            modifiers: [.publicModifier],
            name: .identifier("Response"),
            initializer: TypeInitializerClauseSyntax(value: TypeSyntax("E.Response")),
        )
    }

    private static var pathProperty: VariableDeclSyntax {
        VariableDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(2)))
            ],
            bindingSpecifier: .keyword(.var),
            bindings: PatternBindingListSyntax {
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("path")),
                    typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("String")),
                    accessorBlock: AccessorBlockSyntax(
                        accessors: .getter(
                            CodeBlockItemListSyntax {
                                ExprSyntax(
                                    MemberAccessExprSyntax(
                                        base: DeclReferenceExprSyntax(baseName: .identifier("url")),
                                        name: .identifier("path"),
                                    )
                                )
                            }
                        )
                    ),
                )
            },
        )
    }

    private static var urlProperty: VariableDeclSyntax {
        VariableDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.private, leadingTrivia: .newlines(2)))
            ],
            bindingSpecifier: .keyword(.let),
            bindings: PatternBindingListSyntax {
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("url")),
                    typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("URL")),
                )
            },
        )
    }

    private static var urlInitializer: InitializerDeclSyntax {
        InitializerDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(2)))
            ],
            signature: FunctionSignatureSyntax(
                parameterClause: FunctionParameterClauseSyntax {
                    FunctionParameterSyntax(
                        firstName: .identifier("url"),
                        type: TypeSyntax("URL"),
                    )
                }
            ),
            body: CodeBlockSyntax {
                selfURLAssignment
            },
        )
    }

    private static var optionalURLInitializer: InitializerDeclSyntax {
        InitializerDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(2)))
            ],
            optionalMark: .postfixQuestionMarkToken(),
            signature: FunctionSignatureSyntax(
                parameterClause: FunctionParameterClauseSyntax {
                    FunctionParameterSyntax(
                        firstName: .identifier("url"),
                        type: TypeSyntax("URL?"),
                    )
                }
            ),
            body: CodeBlockSyntax {
                guardURL
                selfURLAssignment
            },
        )
    }

    private static var guardURL: GuardStmtSyntax {
        GuardStmtSyntax(
            conditions: ConditionElementListSyntax {
                ConditionElementSyntax(
                    condition: .optionalBinding(
                        OptionalBindingConditionSyntax(
                            bindingSpecifier: .keyword(.let),
                            pattern: IdentifierPatternSyntax(identifier: .identifier("url")),
                            initializer: InitializerClauseSyntax(
                                value: DeclReferenceExprSyntax(baseName: .identifier("url"))
                            ),
                        )
                    )
                )
            },
            body: CodeBlockSyntax {
                ReturnStmtSyntax(expression: NilLiteralExprSyntax())
            },
        )
    }

    private static var selfURLAssignment: ExprSyntax {
        ExprSyntax(
            SequenceExprSyntax(
                elements: ExprListSyntax {
                    MemberAccessExprSyntax(
                        base: DeclReferenceExprSyntax(baseName: .keyword(.self)),
                        name: .identifier("url"),
                    )
                    AssignmentExprSyntax()
                    DeclReferenceExprSyntax(baseName: .identifier("url"))
                }
            )
        )
    }

    private static var requestFunction: FunctionDeclSyntax {
        FunctionDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(2)))
            ],
            name: .identifier("request"),
            signature: FunctionSignatureSyntax(
                parameterClause: FunctionParameterClauseSyntax {
                    FunctionParameterSyntax(
                        firstName: .identifier("with"),
                        secondName: .identifier("baseURL"),
                        type: TypeSyntax("URL"),
                    )
                },
                effectSpecifiers: FunctionEffectSpecifiersSyntax(
                    throwsClause: ThrowsClauseSyntax(throwsSpecifier: .keyword(.throws))
                ),
                returnClause: ReturnClauseSyntax(type: TypeSyntax("URLRequest?")),
            ),
            body: CodeBlockSyntax {
                urlRequestVariable
                httpMethodAssignment
                ReturnStmtSyntax(expression: DeclReferenceExprSyntax(baseName: .identifier("urlRequest")))
            },
        )
    }

    private static var urlRequestVariable: VariableDeclSyntax {
        VariableDeclSyntax(
            bindingSpecifier: .keyword(.var),
            bindings: PatternBindingListSyntax {
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("urlRequest")),
                    initializer: InitializerClauseSyntax(
                        value: FunctionCallExprSyntax(
                            calledExpression: DeclReferenceExprSyntax(baseName: .identifier("URLRequest")),
                            leftParen: .leftParenToken(),
                            arguments: LabeledExprListSyntax {
                                LabeledExprSyntax(
                                    label: "url",
                                    expression: DeclReferenceExprSyntax(baseName: .identifier("url")),
                                )
                            },
                            rightParen: .rightParenToken(),
                        )
                    ),
                )
            },
        )
    }

    private static var httpMethodAssignment: ExprSyntax {
        ExprSyntax(
            SequenceExprSyntax(
                elements: ExprListSyntax {
                    MemberAccessExprSyntax(
                        base: DeclReferenceExprSyntax(baseName: .identifier("urlRequest")),
                        name: .identifier("httpMethod"),
                    )
                    AssignmentExprSyntax()
                    StringLiteralExprSyntax(content: "GET")
                }
            )
        )
    }

    private static var responseFunction: FunctionDeclSyntax {
        FunctionDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(2))),
                .staticModifier,
            ],
            name: .identifier("response"),
            signature: FunctionSignatureSyntax(
                parameterClause: FunctionParameterClauseSyntax {
                    FunctionParameterSyntax(
                        firstName: .identifier("from"),
                        secondName: .identifier("data"),
                        type: TypeSyntax("Data"),
                    )
                    FunctionParameterSyntax(
                        firstName: .identifier("urlResponse"),
                        type: TypeSyntax("HTTPURLResponse"),
                    )
                },
                effectSpecifiers: FunctionEffectSpecifiersSyntax(
                    throwsClause: ThrowsClauseSyntax(throwsSpecifier: .keyword(.throws))
                ),
                returnClause: ReturnClauseSyntax(type: TypeSyntax("E.Response")),
            ),
            body: CodeBlockSyntax {
                ExprSyntax(
                    TryExprSyntax(
                        expression: FunctionCallExprSyntax(
                            calledExpression: MemberAccessExprSyntax(
                                base: DeclReferenceExprSyntax(baseName: .identifier("E")),
                                name: .identifier("response"),
                            ),
                            leftParen: .leftParenToken(),
                            arguments: LabeledExprListSyntax {
                                LabeledExprSyntax(
                                    label: "from",
                                    expression: DeclReferenceExprSyntax(baseName: .identifier("data")),
                                )
                                LabeledExprSyntax(
                                    label: "urlResponse",
                                    expression: DeclReferenceExprSyntax(baseName: .identifier("urlResponse")),
                                )
                            },
                            rightParen: .rightParenToken(),
                        )
                    )
                )
            },
        )
    }
}
