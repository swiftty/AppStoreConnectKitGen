public import Foundation
public import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftBasicFormat

/// A Swift source file represented as a swift-syntax tree.
///
/// The tree is the source of truth: it is rendered to text only when needed,
/// so callers can compose and transform it before writing it out.
public struct SwiftSourceFile: Sendable {
    /// The syntax tree of the file.
    public var syntax: SourceFileSyntax

    public init(syntax: SourceFileSyntax) {
        self.syntax = syntax
    }

    /// Renders the syntax tree as Swift source text.
    ///
    /// The tree is passed through `BasicFormat` so that declarations,
    /// members and statements are separated by newlines and indented
    /// according to their nesting.
    public func render() -> String {
        render(using: BasicFormat())
    }

    /// Renders the syntax tree using a specific formatter.
    ///
    /// The result always ends with a newline so that the rendered text is a
    /// well-formed source file when written to disk.
    func render(using format: BasicFormat) -> String {
        let text = syntax.formatted(using: format).description
        return text.hasSuffix("\n") ? text : text + "\n"
    }

    /// Renders the source and writes it to `url`, replacing any existing file.
    ///
    /// - Parameter url: The file URL to write to. Parent directories must exist.
    /// - Returns: `url`, for chaining.
    @discardableResult
    public func write(to url: URL) throws -> URL {
        try write(to: url, using: BasicFormat())
    }

    /// Renders the source with a specific formatter and writes it to `url`.
    @discardableResult
    func write(to url: URL, using format: BasicFormat) throws -> URL {
        try render(using: format).write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
