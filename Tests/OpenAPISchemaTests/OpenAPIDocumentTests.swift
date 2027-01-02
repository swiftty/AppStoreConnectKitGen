import Foundation
import Forma
import FormaJSON
import Testing
@testable import OpenAPISchema

@Suite
struct OpenAPIDocumentTests {
    private func fixture() throws -> Data {
        let url = try #require(
            Bundle.module.url(
                forResource: "openapi.oas",
                withExtension: "json",
                subdirectory: "Fixtures",
            )
        )
        return try Data(contentsOf: url)
    }

    private func decodeFixture() throws -> OpenAPIDocument {
        try FormaJSON::JSONDecoder().decode(OpenAPIDocument.self, from: fixture())
    }

    @Test
    func `decodes the document header`() throws {
        let document = try decodeFixture()

        #expect(document.openapi == "3.0.1")
        #expect(document.info.title == "App Store Connect API")
        #expect(document.info.version == "4.6.1")
        #expect(document.servers?.first?.url == "https://api.appstoreconnect.apple.com/")
        #expect(document.security?.first?["itc-bearer-token"]?.isEmpty == true)
    }

    @Test
    func `maps paths and operations`() throws {
        let document = try decodeFixture()

        #expect(document.paths?.count == 1032)

        let path = try #require(document.paths?["/v1/accessibilityDeclarations/{id}"])
        let operation = try #require(path.get)

        #expect(operation.operationId == "accessibilityDeclarations_getInstance")
        #expect(operation.tags == ["AccessibilityDeclarations"])

        let parameter = try #require(operation.parameters?.first)
        #expect(parameter.name == "fields[accessibilityDeclarations]")
        #expect(parameter.location == "query")
        #expect(parameter.style == "form")
        #expect(parameter.explode == false)
        #expect(parameter.required == false)
        #expect(parameter.schema?.type == "array")
        #expect(parameter.schema?.items?.type == "string")
        #expect(parameter.schema?.items?.enumeration?.count == 11)

        let response = try #require(operation.responses["200"])
        #expect(response.description == "Single AccessibilityDeclaration")
        #expect(
            response.content?["application/json"]?.schema?.ref
                == "#/components/schemas/AccessibilityDeclarationResponse"
        )
    }

    @Test
    func `maps component schemas`() throws {
        let document = try decodeFixture()
        let schemas = try #require(document.components?.schemas)

        #expect(schemas.count == 1517)

        let schema = try #require(schemas["AccessibilityDeclaration"])
        #expect(schema.type == "object")
        #expect(schema.title == "AccessibilityDeclaration")
        #expect(schema.required == ["id", "type"])
        #expect(schema.properties?["id"]?.type == "string")
        #expect(schema.properties?["links"]?.ref == "#/components/schemas/ResourceLinks")

        let securityScheme = try #require(document.components?.securitySchemes?["itc-bearer-token"])
        #expect(securityScheme.type == "http")
        #expect(securityScheme.scheme == "bearer")
        #expect(securityScheme.bearerFormat == "JWT")

        let map = try #require(schemas["StringToStringMap"])
        #expect(map.type == "object")
        #expect(map.additionalProperties?.type == "string")
    }

    @Test
    func `maps composed schemas`() throws {
        let document = try decodeFixture()
        let schemas = try #require(document.components?.schemas)

        let composed = try #require(schemas["AppAssetLibraryImageAcceptedAttributes"])
        #expect(composed.allOf?.count == 2)
        #expect(composed.allOf?.first?.ref == "#/components/schemas/AppAssetLibraryImageCommonAttributes")
        #expect(composed.allOf?.last?.type == "object")

        let polymorphic = try #require(schemas["AlternativeDistributionPackageVersionsResponse"])
        let included = try #require(polymorphic.properties?["included"]?.items)
        #expect(included.oneOf?.count == 3)
        #expect(included.discriminator?.propertyName == "type")
        #expect(
            included.discriminator?.mapping?["alternativeDistributionPackages"]
                == "#/components/schemas/AlternativeDistributionPackage"
        )
    }
}
