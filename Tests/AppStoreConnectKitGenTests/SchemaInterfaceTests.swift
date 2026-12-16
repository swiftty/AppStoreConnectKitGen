import Foundation
import OpenAPISchema
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct SchemaInterfaceTests {
    private func render(_ name: String) -> String {
        let document = SchemaFixture.document()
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

        #expect(source.contains("public var `self`: URL"))
        #expect(source.contains("public init(self _self: URL)"))
        #expect(source.contains("self.`self` = _self"))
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
