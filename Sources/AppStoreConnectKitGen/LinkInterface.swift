import SwiftSyntax
import SwiftSyntaxBuilder

/// The `Link` type used by generated `uri-reference` properties such as
/// `response.links.next`.
///
/// `Link` is a schema primitive shared by every generated module, so it is
/// written into the core module next to the component schemas.
public enum LinkInterface: GeneratedSourceFile {
    /// The file name used when writing the interface to a module.
    public static let fileName = "Link.swift"

    /// The interface belongs to the core module of AppStoreConnectKit.
    public static let module = GeneratedModule.appStoreConnectKitCore

    /// Builds the source file containing the `Link` struct.
    public static func makeSourceFile() -> SwiftSourceFile {
        SwiftSourceFile(
            syntax: SourceFileSyntax {
                FoundationImports.foundation
                linkDeclaration.with(\.leadingTrivia, .newlines(2))
            }
        )
    }
}

// MARK: - Declarations

extension LinkInterface {
    private static var linkDeclaration: DeclSyntax {
        DeclSyntax(
            """
            /// A link to another resource or page of the App Store Connect API.
            ///
            /// Links are URI references: most are absolute URLs, but a link may
            /// be relative, in which case `url` resolves it against a base URL.
            public struct Link: Hashable, Codable, Sendable, CustomStringConvertible {
                /// The URL the link refers to.
                public var url: URL

                public init(url: URL) {
                    self.url = url
                }

                /// Creates a link from its URI reference, e.g. `/v1/apps`.
                public init?(string: String) {
                    guard let url = URL(string: string) else { return nil }
                    self.url = url
                }

                public init(from decoder: any Decoder) throws {
                    let container = try decoder.singleValueContainer()
                    let string = try container.decode(String.self)
                    guard let url = URL(string: string) else {
                        throw DecodingError.dataCorruptedError(
                            in: container,
                            debugDescription: "Invalid URL: \\(string)"
                        )
                    }
                    self.url = url
                }

                public func encode(to encoder: any Encoder) throws {
                    var container = encoder.singleValueContainer()
                    try container.encode(url.absoluteString)
                }

                public var description: String {
                    url.absoluteString
                }
            }
            """
        )
    }
}
