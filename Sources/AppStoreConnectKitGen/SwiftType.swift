public import SwiftSyntax
import SwiftSyntaxBuilder

/// A Swift type produced by mapping an OpenAPI schema.
public indirect enum SwiftType: Hashable, Sendable {
    /// `String`.
    case string
    /// `Int`.
    case integer
    /// `Double`.
    case number
    /// `Bool`.
    case boolean
    /// `Data`, used for binary payloads and unconstrained schemas.
    case data
    /// `URL`, used for `uri` strings.
    case url
    /// `Link`, used for `uri-reference` strings such as `response.links.next`.
    case link
    /// A schema without constraints, rendered as `Data`.
    case any
    /// A named type declared for a component schema or a nested object.
    case reference(String)
    /// An array of the wrapped type.
    case array(SwiftType)
    /// A dictionary keyed by `String`.
    case dictionary(SwiftType)
    /// An optional value.
    case optional(SwiftType)

    /// The type as a swift-syntax node.
    public var syntax: TypeSyntax {
        switch self {
        case .string:
            TypeSyntax("String")
        case .integer:
            TypeSyntax("Int")
        case .number:
            TypeSyntax("Double")
        case .boolean:
            TypeSyntax("Bool")
        case .data, .any:
            TypeSyntax("Data")
        case .url:
            TypeSyntax("URL")
        case .link:
            TypeSyntax("Link")
        case .reference(let name):
            TypeSyntax(IdentifierTypeSyntax(name: .identifier(SwiftName.escaped(name))))
        case .array(let element):
            TypeSyntax(ArrayTypeSyntax(element: element.syntax))
        case .dictionary(let value):
            TypeSyntax(
                DictionaryTypeSyntax(
                    key: TypeSyntax("String"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    value: value.syntax,
                )
            )
        case .optional(let wrapped):
            TypeSyntax(OptionalTypeSyntax(wrappedType: wrapped.syntax))
        }
    }

    /// The type made optional, without adding a second `?`.
    public var optionalized: SwiftType {
        if case .optional = self {
            return self
        }
        return .optional(self)
    }

    /// Whether the type already ends in `?`.
    public var isOptional: Bool {
        if case .optional = self {
            return true
        }
        return false
    }

    /// The type without a top-level optional.
    var unwrapped: SwiftType {
        if case .optional(let wrapped) = self {
            return wrapped
        }
        return self
    }

    /// The identifier used for a `oneOf` enum case of this type.
    var caseName: String {
        switch self {
        case .string: "string"
        case .integer: "integer"
        case .number: "number"
        case .boolean: "boolean"
        case .data, .any: "data"
        case .url: "url"
        case .link: "link"
        case .reference(let name):
            SwiftName.lowerCamelCased(String(name.filter { $0 != "`" }))
        case .array, .dictionary: "values"
        case .optional(let wrapped): wrapped.caseName
        }
    }
}
