import Foundation
import Forma
import FormaJSON
import OpenAPISchema
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct SchemaInterfaceTests {
    private func render(_ name: String) -> String {
        render(name, in: SchemaFixture.document())
    }

    private func render(_ name: String, in document: OpenAPIDocument) -> String {
        guard let schema = SchemaFixture.schema(named: name, in: document) else {
            fatalError("missing fixture schema \(name)")
        }
        return SchemaInterface(
            name: name,
            schema: schema,
            document: document,
            module: .appStoreConnectKitCore,
        ).render()
    }

    private func decode(_ json: String) throws -> OpenAPIDocument {
        try FormaJSON::JSONDecoder().decode(OpenAPIDocument.self, from: Data(json.utf8))
    }

    @Test
    func rendersAccessibilityDeclarationSource() {
        #expect(render("AccessibilityDeclaration") == Self.expectedAccessibilityDeclarationSource)
    }

    @Test
    func mapsMultiCaseEnum() {
        let source = render("Platform")

        #expect(
            source.contains(
                "public struct Platform: Hashable, Codable, RawRepresentable, CustomStringConvertible, Sendable {"
            )
        )
        #expect(source.contains("public static var iOS: Self { Self(rawValue: \"IOS\") }"))
        #expect(source.contains("public static var macOS: Self { Self(rawValue: \"MAC_OS\") }"))
        #expect(source.contains("public static var tvOS: Self { Self(rawValue: \"TV_OS\") }"))
        #expect(source.contains("public static var visionOS: Self { Self(rawValue: \"VISION_OS\") }"))
        #expect(source.contains("public var rawValue: String"))
    }

    @Test
    func hoistsNestedObjectsIntoExtensions() {
        let source = render("App")

        #expect(source.contains("extension App {"))
        #expect(source.contains("public struct Attributes: Hashable, Codable, Sendable {"))
        #expect(source.contains("public struct Relationships: Hashable, Codable, Sendable {"))
        #expect(source.contains("extension App.Attributes {"))
        #expect(source.contains("extension App.Relationships {"))
        #expect(source.contains("extension App.Relationships.AppStoreIcon.DataValue {"))
    }

    @Test
    func escapesReservedPropertyNames() {
        let source = render("DocumentLinks")

        #expect(source.contains("public var `self`: Link"))
        #expect(source.contains("public init(self _self: Link)"))
        #expect(source.contains("self.`self` = _self"))
    }

    @Test
    func mapsUriReferencesToLink() {
        let source = render("PagedDocumentLinks")

        #expect(source.contains("public var `self`: Link"))
        #expect(source.contains("public var first: Link?"))
        #expect(source.contains("public var next: Link?"))
    }

    @Test
    func mapsUrisToURL() {
        #expect(render("App").contains("public var accessibilityUrl: URL?"))
    }

    @Test
    func mapsAdditionalPropertiesToDictionary() {
        #expect(
            render("StringToStringMap")
                == "import Foundation\n\npublic typealias StringToStringMap = [String: String]\n")
    }

    @Test
    func mapsAllOfByMergingMembers() {
        let source = render("AppAssetLibraryImageAcceptedAttributes")

        #expect(
            source.contains("public struct AppAssetLibraryImageAcceptedAttributes: Hashable, Codable, Sendable {")
        )
        // inherited from AppAssetLibraryImageCommonAttributes
        #expect(source.contains("public var category: AppAssetLibraryAssetCategory?"))
        #expect(source.contains("public var state: AppAssetLibraryAssetState"))
    }

    @Test
    func mapsOneOfToEnum() {
        let source = render("AlternativeDistributionPackageVersionsResponse")

        #expect(source.contains("public enum Included: Hashable, Codable, Sendable {"))
        #expect(source.contains("case alternativeDistributionPackageDelta(AlternativeDistributionPackageDelta)"))
        #expect(source.contains("public init(from decoder: any Decoder) throws {"))
        #expect(source.contains("public func encode(to encoder: any Encoder) throws {"))
    }

    @Test
    func mapsArrayReferences() {
        let source = render("AlternativeDistributionPackageVersionsResponse")

        #expect(source.contains("public var data: [AlternativeDistributionPackageVersion]"))
    }

    @Test
    func mapsEmptyAdditionalProperties() {
        #expect(render("ErrorResponse").contains("public var meta: [String: Data]?"))
    }

    @Test
    func defaultsSingleCaseTypeButNotMultiCaseType() {
        let nomination = render("Nomination")

        // The resource type is fixed, so it gets a default.
        #expect(nomination.contains("public var type: `Type` = .nominations"))
        #expect(nomination.contains("type: `Type` = .nominations,"))
        // The nomination kind has several cases, so it stays undefaulted.
        #expect(nomination.contains("public var type: `Type`?"))
        #expect(!nomination.contains("public var type: `Type`? = ."))
    }

    @Test
    func documentsDescriptionsAsDocComments() throws {
        let document = try decode(Self.descriptionsDocumentJSON)

        let resource = render("Resource", in: document)
        #expect(resource.contains("/// A resource.\npublic struct Resource"))
        #expect(resource.contains("/// The resource id.\n    public var id: String"))
        #expect(resource.contains("/// The states of the resource.\n    public var states: [States]?"))
        #expect(resource.contains("/// A state.\n    public struct States"))

        // A root that maps to a typealias documents the typealias.
        #expect(
            render("Values", in: document)
                .contains("/// The values.\npublic typealias Values = [ValuesElement]")
        )
        #expect(
            render("Lookup", in: document)
                .contains("/// The lookup.\npublic typealias Lookup = [String: String]")
        )
        #expect(
            render("ResourceAlias", in: document)
                .contains("/// A resource alias.\npublic typealias ResourceAlias = Resource")
        )

        // A merged allOf keeps the composed schema's description.
        #expect(render("Combined", in: document).contains("/// A combined resource.\npublic struct Combined"))

        // oneOf members document their cases.
        let payload = render("Payload", in: document)
        #expect(payload.contains("/// The payload.\npublic enum Payload"))
        #expect(payload.contains("/// A string payload.\n    case string(String)"))
        #expect(payload.contains("/// An integer payload.\n    case integer(Int)"))
    }

    private static let descriptionsDocumentJSON = """
        {
          "openapi": "3.0.1",
          "info": { "title": "Descriptions", "version": "1.0.0" },
          "components": {
            "schemas": {
              "Resource": {
                "type": "object",
                "description": "A resource.",
                "properties": {
                  "id": { "type": "string", "description": "The resource id." },
                  "states": {
                    "type": "array",
                    "description": "The states of the resource.",
                    "items": { "type": "string", "enum": ["ON", "OFF"], "description": "A state." }
                  }
                },
                "required": ["id"]
              },
              "Values": {
                "type": "array",
                "description": "The values.",
                "items": { "type": "object", "properties": { "value": { "type": "string" } } }
              },
              "Lookup": {
                "type": "object",
                "description": "The lookup.",
                "additionalProperties": { "type": "string" }
              },
              "Payload": {
                "description": "The payload.",
                "oneOf": [
                  { "type": "string", "description": "A string payload." },
                  { "type": "integer", "description": "An integer payload." }
                ]
              },
              "ResourceAlias": {
                "$ref": "#/components/schemas/Resource",
                "description": "A resource alias."
              },
              "Combined": {
                "description": "A combined resource.",
                "allOf": [{ "$ref": "#/components/schemas/Resource" }]
              }
            }
          }
        }
        """

    private static let expectedAccessibilityDeclarationSource = """
        import Foundation

        public struct AccessibilityDeclaration: Hashable, Codable, Sendable {
            public var type: `Type` = .accessibilityDeclarations

            public var id: String

            public var attributes: Attributes?

            public var links: ResourceLinks?

            public init(
                type: `Type` = .accessibilityDeclarations,
                id: String,
                attributes: Attributes? = nil,
                links: ResourceLinks? = nil
            ) {
                self.type = type
                self.id = id
                self.attributes = attributes
                self.links = links
            }

            private enum CodingKeys: String, CodingKey {
                case type
                case id
                case attributes
                case links
            }
        }

        extension AccessibilityDeclaration {
            public enum `Type`: String, Hashable, Codable, Sendable {
                case accessibilityDeclarations
            }

            public struct Attributes: Hashable, Codable, Sendable {
                public var deviceFamily: DeviceFamily?

                public var state: State?

                public var supportsAudioDescriptions: Bool?

                public var supportsCaptions: Bool?

                public var supportsDarkInterface: Bool?

                public var supportsDifferentiateWithoutColorAlone: Bool?

                public var supportsLargerText: Bool?

                public var supportsReducedMotion: Bool?

                public var supportsSufficientContrast: Bool?

                public var supportsVoiceControl: Bool?

                public var supportsVoiceover: Bool?

                public init(
                    deviceFamily: DeviceFamily? = nil,
                    state: State? = nil,
                    supportsAudioDescriptions: Bool? = nil,
                    supportsCaptions: Bool? = nil,
                    supportsDarkInterface: Bool? = nil,
                    supportsDifferentiateWithoutColorAlone: Bool? = nil,
                    supportsLargerText: Bool? = nil,
                    supportsReducedMotion: Bool? = nil,
                    supportsSufficientContrast: Bool? = nil,
                    supportsVoiceControl: Bool? = nil,
                    supportsVoiceover: Bool? = nil
                ) {
                    self.deviceFamily = deviceFamily
                    self.state = state
                    self.supportsAudioDescriptions = supportsAudioDescriptions
                    self.supportsCaptions = supportsCaptions
                    self.supportsDarkInterface = supportsDarkInterface
                    self.supportsDifferentiateWithoutColorAlone = supportsDifferentiateWithoutColorAlone
                    self.supportsLargerText = supportsLargerText
                    self.supportsReducedMotion = supportsReducedMotion
                    self.supportsSufficientContrast = supportsSufficientContrast
                    self.supportsVoiceControl = supportsVoiceControl
                    self.supportsVoiceover = supportsVoiceover
                }

                private enum CodingKeys: String, CodingKey {
                    case deviceFamily
                    case state
                    case supportsAudioDescriptions
                    case supportsCaptions
                    case supportsDarkInterface
                    case supportsDifferentiateWithoutColorAlone
                    case supportsLargerText
                    case supportsReducedMotion
                    case supportsSufficientContrast
                    case supportsVoiceControl
                    case supportsVoiceover
                }
            }
        }

        extension AccessibilityDeclaration.Attributes {
            public struct State: Hashable, Codable, RawRepresentable, CustomStringConvertible, Sendable {
                public static var draft: Self { Self(rawValue: "DRAFT") }
                public static var published: Self { Self(rawValue: "PUBLISHED") }
                public static var replaced: Self { Self(rawValue: "REPLACED") }
                public var description: String { return rawValue }
                public var rawValue: String
                public init(rawValue: String) {
                    self.rawValue = rawValue
                }
            }
        }

        """
}
