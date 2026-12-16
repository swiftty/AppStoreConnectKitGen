import SwiftSyntax
import SwiftSyntaxBuilder

/// The imports needed by generated code that works with Foundation networking types.
enum FoundationImports {
    /// `import Foundation`.
    static var foundation: ImportDeclSyntax {
        ImportDeclSyntax(
            path: ImportPathComponentListSyntax {
                ImportPathComponentSyntax(name: .identifier("Foundation"))
            }
        )
    }

    /// `import FoundationNetworking` on platforms that need it.
    ///
    /// `HTTPURLResponse` and `URLRequest` live in `FoundationNetworking` on
    /// platforms that do not ship them in `Foundation`.
    static var foundationNetworking: IfConfigDeclSyntax {
        IfConfigDeclSyntax(
            clauses: IfConfigClauseListSyntax {
                IfConfigClauseSyntax(
                    poundKeyword: .poundIfToken(),
                    condition: canImportFoundationNetworking,
                    elements: .statements(
                        CodeBlockItemListSyntax {
                            ImportDeclSyntax(
                                path: ImportPathComponentListSyntax {
                                    ImportPathComponentSyntax(name: .identifier("FoundationNetworking"))
                                }
                            )
                        }
                    ),
                )
            }
        )
    }

    private static var canImportFoundationNetworking: ExprSyntax {
        ExprSyntax(
            FunctionCallExprSyntax(
                calledExpression: DeclReferenceExprSyntax(baseName: .identifier("canImport")),
                leftParen: .leftParenToken(),
                arguments: LabeledExprListSyntax {
                    LabeledExprSyntax(
                        expression: DeclReferenceExprSyntax(baseName: .identifier("FoundationNetworking"))
                    )
                },
                rightParen: .rightParenToken(),
            )
        )
    }
}
