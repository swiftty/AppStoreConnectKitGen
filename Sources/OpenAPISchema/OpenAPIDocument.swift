public import protocol Swift::Decodable
public import protocol Swift::Decoder
package import Forma

/// A decoded OpenAPI 3.0 document.
///
/// See <https://spec.openapis.org/oas/v3.0.1.html>.
@Decodable
package struct OpenAPIDocument: Swift::Decodable {
    package var openapi: String
    package var info: OpenAPIDocument.Info
    package var servers: [OpenAPIDocument.Server]?
    package var paths: KeyValuePairs<String, OpenAPIDocument.PathItem>?
    package var components: OpenAPIDocument.Components?
    package var security: [KeyValuePairs<String, [String]>]?
    package var tags: [OpenAPIDocument.Tag]?
    package var externalDocs: OpenAPIDocument.ExternalDocs?
}

// The `@Decodable` expansions of nested declarations are emitted at file
// scope, so stored property types are qualified with `OpenAPIDocument`.
extension OpenAPIDocument {
    @Decodable
    package struct Info: Swift::Decodable {
        package var title: String
        package var description: String?
        package var termsOfService: String?
        package var contact: OpenAPIDocument.Contact?
        package var license: OpenAPIDocument.License?
        package var version: String
    }

    @Decodable
    package struct Contact: Swift::Decodable {
        package var name: String?
        package var url: String?
        package var email: String?
    }

    @Decodable
    package struct License: Swift::Decodable {
        package var name: String
        package var url: String?
    }

    @Decodable
    package struct Server: Swift::Decodable {
        package var url: String
        package var description: String?
        package var variables: KeyValuePairs<String, OpenAPIDocument.ServerVariable>?
    }

    @Decodable
    package struct ServerVariable: Swift::Decodable {
        package var enumeration: [String]?
        package var defaultValue: String?
        package var description: String?

        private enum CodingKeys: String, CodingKey {
            case enumeration = "enum"
            case defaultValue = "default"
            case description
        }
    }

    @Decodable
    package struct PathItem: Swift::Decodable {
        package var ref: String?
        package var summary: String?
        package var description: String?
        package var get: OpenAPIDocument.Operation?
        package var put: OpenAPIDocument.Operation?
        package var post: OpenAPIDocument.Operation?
        package var delete: OpenAPIDocument.Operation?
        package var options: OpenAPIDocument.Operation?
        package var head: OpenAPIDocument.Operation?
        package var patch: OpenAPIDocument.Operation?
        package var trace: OpenAPIDocument.Operation?
        package var servers: [OpenAPIDocument.Server]?
        package var parameters: [OpenAPIDocument.Parameter]?

        private enum CodingKeys: String, CodingKey {
            case ref = "$ref"
            case summary
            case description
            case get
            case put
            case post
            case delete
            case options
            case head
            case patch
            case trace
            case servers
            case parameters
        }
    }

    @Decodable
    package struct Operation: Swift::Decodable {
        package var tags: [String]?
        package var summary: String?
        package var description: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
        package var operationId: String?
        package var parameters: [OpenAPIDocument.Parameter]?
        package var requestBody: OpenAPIDocument.RequestBody?
        package var responses: KeyValuePairs<String, OpenAPIDocument.Response>
        package var callbacks: KeyValuePairs<String, KeyValuePairs<String, OpenAPIDocument.PathItem>>?
        package var deprecated: Bool?
        package var security: [KeyValuePairs<String, [String]>]?
        package var servers: [OpenAPIDocument.Server]?
    }

    @Decodable
    package struct Parameter: Swift::Decodable {
        package var name: String
        package var location: String
        package var description: String?
        package var required: Bool?
        package var deprecated: Bool?
        package var allowEmptyValue: Bool?
        package var style: String?
        package var explode: Bool?
        package var allowReserved: Bool?
        package var schema: OpenAPIDocument.Schema?
        package var example: String?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>?

        private enum CodingKeys: String, CodingKey {
            case name
            case location = "in"
            case description
            case required
            case deprecated
            case allowEmptyValue
            case style
            case explode
            case allowReserved
            case schema
            case example
            case examples
            case content
        }
    }

    @Decodable
    package struct RequestBody: Swift::Decodable {
        package var description: String?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>
        package var required: Bool?
    }

    @Decodable
    package struct MediaType: Swift::Decodable {
        package var schema: OpenAPIDocument.Schema?
        package var example: String?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var encoding: KeyValuePairs<String, OpenAPIDocument.Encoding>?
    }

    @Decodable
    package struct Encoding: Swift::Decodable {
        package var contentType: String?
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var style: String?
        package var explode: Bool?
        package var allowReserved: Bool?
    }

    @Decodable
    package struct Response: Swift::Decodable {
        package var description: String
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>?
        package var links: KeyValuePairs<String, OpenAPIDocument.Link>?
    }

    @Decodable
    package struct Header: Swift::Decodable {
        package var description: String?
        package var required: Bool?
        package var deprecated: Bool?
        package var allowEmptyValue: Bool?
        package var style: String?
        package var explode: Bool?
        package var allowReserved: Bool?
        package var schema: OpenAPIDocument.Schema?
        package var example: String?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>?
    }

    @Decodable
    package struct Example: Swift::Decodable {
        package var summary: String?
        package var description: String?
        package var value: String?
        package var externalValue: String?
    }

    @Decodable
    package struct Link: Swift::Decodable {
        package var operationRef: String?
        package var operationId: String?
        package var parameters: [String: String]?
        package var description: String?
        package var server: OpenAPIDocument.Server?
    }

    @Decodable
    package struct Components: Swift::Decodable {
        package var schemas: KeyValuePairs<String, OpenAPIDocument.Schema>?
        package var responses: KeyValuePairs<String, OpenAPIDocument.Response>?
        package var parameters: KeyValuePairs<String, OpenAPIDocument.Parameter>?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var requestBodies: KeyValuePairs<String, OpenAPIDocument.RequestBody>?
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var securitySchemes: KeyValuePairs<String, OpenAPIDocument.SecurityScheme>?
        package var links: KeyValuePairs<String, OpenAPIDocument.Link>?
        package var callbacks: KeyValuePairs<String, OpenAPIDocument.PathItem>?
    }

    /// A JSON Schema object embedded in an OpenAPI document.
    ///
    /// Every field is optional because `Schema Object` fields are optional and
    /// because a schema may consist solely of a `$ref`.
    @Decodable
    package struct Schema: Swift::Decodable {
        package var ref: String?
        package var title: String?
        package var description: String?
        package var type: String?
        package var format: String?
        package var enumeration: [String]?
        package var nullable: Bool?
        package var deprecated: Bool?
        package var readOnly: Bool?
        package var writeOnly: Bool?
        package var required: [String]?
        package var properties: KeyValuePairs<String, OpenAPIDocument.Schema>?
        package var allOf: [OpenAPIDocument.Schema]?
        package var oneOf: [OpenAPIDocument.Schema]?
        package var anyOf: [OpenAPIDocument.Schema]?
        package var discriminator: OpenAPIDocument.Discriminator?
        package var maximum: Double?
        package var minimum: Double?
        package var pattern: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
        package var xml: OpenAPIDocument.XML?

        @Deferred package var items: OpenAPIDocument.Schema?
        @Deferred package var additionalProperties: OpenAPIDocument.Schema?
        @Deferred package var not: OpenAPIDocument.Schema?

        private enum CodingKeys: String, CodingKey {
            case ref = "$ref"
            case title
            case description
            case type
            case format
            case enumeration = "enum"
            case nullable
            case deprecated
            case readOnly
            case writeOnly
            case required
            case properties
            case items
            case additionalProperties
            case allOf
            case oneOf
            case anyOf
            case not
            case discriminator
            case maximum
            case minimum
            case pattern
            case externalDocs
            case xml
        }
    }

    @Decodable
    package struct Discriminator: Swift::Decodable {
        package var propertyName: String
        package var mapping: [String: String]?
    }

    @Decodable
    package struct XML: Swift::Decodable {
        package var name: String?
        package var namespace: String?
        package var prefix: String?
        package var attribute: Bool?
        package var wrapped: Bool?
    }

    @Decodable
    package struct SecurityScheme: Swift::Decodable {
        package var type: String
        package var description: String?
        package var name: String?
        package var location: String?
        package var scheme: String?
        package var bearerFormat: String?
        package var flows: OpenAPIDocument.OAuthFlows?
        package var openIdConnectUrl: String?

        private enum CodingKeys: String, CodingKey {
            case type
            case description
            case name
            case location = "in"
            case scheme
            case bearerFormat
            case flows
            case openIdConnectUrl
        }
    }

    @Decodable
    package struct OAuthFlows: Swift::Decodable {
        package var implicit: OpenAPIDocument.OAuthFlow?
        package var password: OpenAPIDocument.OAuthFlow?
        package var clientCredentials: OpenAPIDocument.OAuthFlow?
        package var authorizationCode: OpenAPIDocument.OAuthFlow?
    }

    @Decodable
    package struct OAuthFlow: Swift::Decodable {
        package var authorizationUrl: String?
        package var tokenUrl: String?
        package var refreshUrl: String?
        package var scopes: [String: String]?
    }

    @Decodable
    package struct Tag: Swift::Decodable {
        package var name: String
        package var description: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
    }

    @Decodable
    package struct ExternalDocs: Swift::Decodable {
        package var description: String?
        package var url: String
    }
}
