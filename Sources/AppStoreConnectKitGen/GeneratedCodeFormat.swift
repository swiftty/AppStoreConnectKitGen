import SwiftBasicFormat
import SwiftSyntax

/// Formats generated Swift code.
///
/// On top of `BasicFormat`, this keeps short blocks on a single line:
/// accessor blocks such as `{ get }` and `{ url.path }`, and code blocks whose
/// only statement is a `return`.
final class GeneratedCodeFormat: BasicFormat {
    override func requiresNewline(between first: TokenSyntax?, and second: TokenSyntax?) -> Bool {
        if first?.keyPathInParent == \AccessorBlockSyntax.leftBrace
            || second?.keyPathInParent == \AccessorBlockSyntax.rightBrace
        {
            return false
        }
        if first?.keyPathInParent == \CodeBlockSyntax.leftBrace,
            second?.keyPathInParent == \CodeBlockSyntax.rightBrace,
            first?.parent?.as(CodeBlockSyntax.self)?.statements.isEmpty == true
        {
            return false
        }
        if isSimpleReturnBlockBoundary(first, second) {
            return false
        }
        if isSingleExpressionClosureBoundary(first, second) {
            return false
        }
        if isSingleExpressionAccessorBoundary(first, second) {
            return false
        }
        return super.requiresNewline(between: first, and: second)
    }

    /// Keeps accessor bodies with a single statement on one line.
    private func isSingleExpressionAccessorBoundary(_ first: TokenSyntax?, _ second: TokenSyntax?) -> Bool {
        if first?.keyPathInParent == \CodeBlockSyntax.leftBrace,
            let block = first?.parent?.as(CodeBlockSyntax.self),
            block.statements.count == 1,
            block.parent?.is(AccessorDeclSyntax.self) == true
        {
            return true
        }
        if second?.keyPathInParent == \CodeBlockSyntax.rightBrace,
            let block = second?.parent?.as(CodeBlockSyntax.self),
            block.statements.count == 1,
            block.parent?.is(AccessorDeclSyntax.self) == true
        {
            return true
        }
        return false
    }

    override func requiresWhitespace(between first: TokenSyntax?, and second: TokenSyntax?) -> Bool {
        if case .keyword(.subscript)? = first?.tokenKind, second?.tokenKind == .leftAngle {
            return false
        }
        return super.requiresWhitespace(between: first, and: second)
    }

    /// Keeps closures with a single statement on one line, e.g. `map { $0.id }`.
    private func isSingleExpressionClosureBoundary(_ first: TokenSyntax?, _ second: TokenSyntax?) -> Bool {
        if first?.keyPathInParent == \ClosureExprSyntax.leftBrace,
            let closure = first?.parent?.as(ClosureExprSyntax.self),
            closure.statements.count == 1
        {
            return true
        }
        if second?.keyPathInParent == \ClosureExprSyntax.rightBrace,
            let closure = second?.parent?.as(ClosureExprSyntax.self),
            closure.statements.count == 1
        {
            return true
        }
        return false
    }

    private func isSimpleReturnBlockBoundary(_ first: TokenSyntax?, _ second: TokenSyntax?) -> Bool {
        if first?.keyPathInParent == \CodeBlockSyntax.leftBrace,
            let block = first?.parent?.as(CodeBlockSyntax.self),
            isSimpleReturnBlock(block)
        {
            return true
        }
        if second?.keyPathInParent == \CodeBlockSyntax.rightBrace,
            let block = second?.parent?.as(CodeBlockSyntax.self),
            isSimpleReturnBlock(block)
        {
            return true
        }
        return false
    }

    private func isSimpleReturnBlock(_ block: CodeBlockSyntax) -> Bool {
        guard block.statements.count == 1, let statement = block.statements.first else {
            return false
        }
        return statement.item.as(ReturnStmtSyntax.self) != nil
    }
}

extension DeclModifierSyntax {
    static var publicModifier: DeclModifierSyntax {
        DeclModifierSyntax(name: .keyword(.public))
    }

    static var staticModifier: DeclModifierSyntax {
        DeclModifierSyntax(name: .keyword(.static))
    }
}
