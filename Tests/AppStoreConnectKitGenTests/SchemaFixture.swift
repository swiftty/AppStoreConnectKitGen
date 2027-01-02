import Forma
import FormaJSON
import Foundation
import OpenAPISchema

/// A subset of the real App Store Connect OpenAPI document.
///
/// `Fixtures/openapi.subset.json` is extracted verbatim from the document used
/// by the `OpenAPISchemaTests` fixture, keeping a set of schemas that cover the
/// shapes the mapper handles: resources with inline attributes and
/// relationships, enums, dictionaries, `allOf`, `oneOf` and error responses.
enum SchemaFixture {
    static func document() -> OpenAPIDocument {
        do {
            return try FormaJSON::JSONDecoder().decode(OpenAPIDocument.self, from: try data())
        } catch {
            fatalError("invalid fixture: \(error)")
        }
    }

    static func schema(named name: String, in document: OpenAPIDocument) -> OpenAPIDocument.Schema? {
        document.components?.schemas?.first(where: { $0.key == name })?.value
    }

    private static func data() throws -> Data {
        guard
            let url = Bundle.module.url(
                forResource: "openapi.subset",
                withExtension: "json",
                subdirectory: "Fixtures",
            )
        else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }
}
