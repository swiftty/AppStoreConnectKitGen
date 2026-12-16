public import Foundation
import SwiftSyntax
import SwiftSyntaxBuilder

/// The `Endpoint` protocol that generated API clients conform to.
///
/// This is runtime support code that is emitted alongside generated
/// endpoints, so it is built as a swift-syntax tree and rendered on demand.
public enum EndpointInterface: GeneratedSourceFile {
    /// The file name used when writing the interface to a module.
    public static let fileName = "Endpoint.swift"

    /// The interface belongs to the core module of AppStoreConnectKit.
    public static let module = GeneratedModule.appStoreConnectKitCore

    /// The server used when the OpenAPI document does not declare one.
    public static let defaultBaseURL = URL(string: "https://api.appstoreconnect.apple.com/")!

    /// Builds the source file containing the `Endpoint` protocol and its
    /// convenience extensions.
    public static func makeSourceFile() -> SwiftSourceFile {
        makeSourceFile(baseURL: defaultBaseURL)
    }

    /// Builds the source file with `baseURL` as the default server of
    /// `URLRequest(endpoint:)`.
    public static func makeSourceFile(baseURL: URL) -> SwiftSourceFile {
        SwiftSourceFile(
            syntax: SourceFileSyntax {
                FoundationImports.foundation
                FoundationImports.foundationNetworking
                protocolDeclaration
                responseExtension
                defaultParametersExtension
                urlRequestExtension(baseURL: baseURL)
            }
        )
    }

    /// Renders the file with `baseURL` as the default server of
    /// `URLRequest(endpoint:)`.
    public static func render(baseURL: URL) -> String {
        makeSourceFile(baseURL: baseURL).render(using: GeneratedCodeFormat())
    }

    /// Writes the file with `baseURL` as the default server of
    /// `URLRequest(endpoint:)`.
    ///
    /// - Parameters:
    ///   - outputPath: The root of the generated package.
    ///   - baseURL: The default server of `URLRequest(endpoint:)`.
    /// - Returns: The URL of the written file.
    @discardableResult
    public static func write(to outputPath: URL, baseURL: URL) throws -> URL {
        let directory = module.sourcesDirectory(in: outputPath)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: fileName)
        try render(baseURL: baseURL).write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

// MARK: - Declarations

extension EndpointInterface {
    private static var protocolDeclaration: ProtocolDeclSyntax {
        ProtocolDeclSyntax(
            modifiers: [
                DeclModifierSyntax(name: .keyword(.public, leadingTrivia: .newlines(2)))
            ],
            name: .identifier("Endpoint"),
            memberBlock: MemberBlockSyntax {
                AssociatedTypeDeclSyntax(name: .identifier("Parameters"))
                AssociatedTypeDeclSyntax(name: .identifier("Response"))
                pathProperty
                parametersProperty
                requestFunction
                staticResponseFunction
            },
        )
    }

    private static var pathProperty: VariableDeclSyntax {
        VariableDeclSyntax(
            bindingSpecifier: .keyword(.var, leadingTrivia: .newlines(2)),
            bindings: PatternBindingListSyntax {
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("path")),
                    typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("String")),
                    accessorBlock: getterAccessor,
                )
            },
        )
    }

    private static var parametersProperty: VariableDeclSyntax {
        VariableDeclSyntax(
            bindingSpecifier: .keyword(.var),
            bindings: PatternBindingListSyntax {
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("parameters")),
                    typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("Parameters")),
                    accessorBlock: getterAccessor,
                )
            },
        )
    }

    private static var requestFunction: FunctionDeclSyntax {
        FunctionDeclSyntax(
            funcKeyword: .keyword(.func, leadingTrivia: .newlines(2)),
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
        )
    }

    private static var staticResponseFunction: FunctionDeclSyntax {
        FunctionDeclSyntax(
            modifiers: [.staticModifier],
            name: .identifier("response"),
            signature: responseSignature,
        )
    }

    private static var responseExtension: ExtensionDeclSyntax {
        ExtensionDeclSyntax(
            extensionKeyword: .keyword(.extension, leadingTrivia: .newlines(2)),
            extendedType: TypeSyntax("Endpoint"),
            memberBlock: MemberBlockSyntax {
                FunctionDeclSyntax(
                    modifiers: [.publicModifier],
                    name: .identifier("response"),
                    signature: responseSignature,
                    body: CodeBlockSyntax {
                        forwardResponseCall
                    },
                )
            },
        )
    }

    private static var defaultParametersExtension: ExtensionDeclSyntax {
        ExtensionDeclSyntax(
            extensionKeyword: .keyword(.extension, leadingTrivia: .newlines(2)),
            extendedType: TypeSyntax("Endpoint"),
            genericWhereClause: GenericWhereClauseSyntax(
                requirements: GenericRequirementListSyntax {
                    GenericRequirementSyntax(
                        requirement: .sameTypeRequirement(
                            SameTypeRequirementSyntax(
                                leftType: SameTypeRequirementSyntax.LeftType(TypeSyntax("Parameters")),
                                equal: .binaryOperator("=="),
                                rightType: SameTypeRequirementSyntax.RightType(TypeSyntax("Never")),
                            )
                        )
                    )
                }
            ),
            memberBlock: MemberBlockSyntax {
                VariableDeclSyntax(
                    modifiers: [.publicModifier],
                    bindingSpecifier: .keyword(.var),
                    bindings: PatternBindingListSyntax {
                        PatternBindingSyntax(
                            pattern: IdentifierPatternSyntax(identifier: .identifier("parameters")),
                            typeAnnotation: TypeAnnotationSyntax(type: TypeSyntax("Parameters")),
                            accessorBlock: AccessorBlockSyntax(
                                accessors: .getter(
                                    CodeBlockItemListSyntax {
                                        fatalErrorCall
                                    }
                                )
                            ),
                        )
                    },
                )
            },
        )
    }

    /// `URLRequest` convenience initializer that builds a request from an
    /// endpoint, e.g. `try URLRequest(endpoint: AccessibilityDeclarationsGetInstance())`.
    private static func urlRequestExtension(baseURL: URL) -> DeclSyntax {
        DeclSyntax(
            """
            extension URLRequest {
                public init?<E: Endpoint>(
                    endpoint: E,
                    baseURL: URL = URL(string: \(StringLiteralExprSyntax(content: baseURL.absoluteString)))!
                ) throws {
                    guard let url = try endpoint.request(with: baseURL) else { return nil }
                    self = url
                }
            }
            """
        )
        .with(\.leadingTrivia, .newlines(2))
    }

    private static var responseSignature: FunctionSignatureSyntax {
        FunctionSignatureSyntax(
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
            returnClause: ReturnClauseSyntax(type: TypeSyntax("Response")),
        )
    }

    private static var getterAccessor: AccessorBlockSyntax {
        AccessorBlockSyntax(
            accessors: .accessors(
                AccessorDeclListSyntax {
                    AccessorDeclSyntax(accessorSpecifier: .keyword(.get))
                }
            )
        )
    }

    private static var forwardResponseCall: ExprSyntax {
        ExprSyntax(
            TryExprSyntax(
                expression: FunctionCallExprSyntax(
                    calledExpression: MemberAccessExprSyntax(
                        base: DeclReferenceExprSyntax(baseName: .keyword(.Self)),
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
    }

    private static var fatalErrorCall: ExprSyntax {
        ExprSyntax(
            FunctionCallExprSyntax(
                calledExpression: DeclReferenceExprSyntax(baseName: .identifier("fatalError")),
                leftParen: .leftParenToken(),
                arguments: [],
                rightParen: .rightParenToken(),
            )
        )
    }
}
