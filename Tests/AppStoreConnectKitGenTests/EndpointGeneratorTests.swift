import Foundation
import OpenAPISchema
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct EndpointGeneratorTests {
    @Test
    func generatesAllOperations() throws {
        let files = try makeGenerator().sourceFiles()

        #expect(
            files.map(\.name) == [
                "AccessibilityDeclarationsGetInstance",
                "AccessibilityDeclarationsDeleteInstance",
                "AccessibilityDeclarationsUpdateInstance",
                "ActorsGetCollection",
                "FinanceReportsGetCollection",
                "NominationsGetCollection",
                "NominationsCreateInstance",
            ]
        )
    }

    @Test
    func rendersActorsEndpointSource() throws {
        let file = try #require(
            try makeGenerator().sourceFiles().first { $0.name == "ActorsGetCollection" }
        )

        #expect(file.render() == Self.expectedActorsEndpointSource)
    }

    @Test
    func generatesGetEndpoint() throws {
        let file = try #require(
            try makeGenerator().sourceFiles().first { $0.name == "AccessibilityDeclarationsGetInstance" })

        #expect(file.method == "GET")
        #expect(file.path == "/v1/accessibilityDeclarations/{id}")
        #expect(file.module == GeneratedModule("AppStoreConnectKit_Apps"))
        #expect(file.imports.map(\.name) == ["AppStoreConnectKitRuntime", "AppStoreConnectKit_Core"])
        #expect(file.fileName == "AccessibilityDeclarationsGetInstance.swift")

        let source = file.render()
        #expect(source.contains("public struct AccessibilityDeclarationsGetInstance: Endpoint {"))
        #expect(source.contains("public typealias Response = AccessibilityDeclarationResponse"))
        #expect(source.contains("return \"/v1/accessibilityDeclarations/\\(id)\""))
        #expect(source.contains("/// the id of the requested resource\n    public var id: String"))
        #expect(source.contains("public var parameters: Parameters = Parameters()"))
        #expect(
            source.contains(
                "URLQueryItem(name: \"fields[accessibilityDeclarations]\", value: parameters.fields[.accessibilityDeclarations]?.map(\\.rawValue).joined(separator: \",\"))"
            )
        )
        #expect(source.contains("case 200:"))
        #expect(source.contains("case 400, 401, 403, 404, 429:"))
        #expect(source.contains("public struct Parameters: Hashable, Sendable {"))
        #expect(source.contains("public struct FieldsAccessibilityDeclarations: Hashable, Codable, RawRepresentable"))
    }

    @Test
    func generatesUpdateEndpointWithBody() throws {
        let file = try #require(
            try makeGenerator().sourceFiles().first { $0.name == "AccessibilityDeclarationsUpdateInstance" })

        let source = file.render()
        #expect(source.contains("urlRequest?.httpMethod = \"PATCH\""))
        #expect(source.contains("public var parameters: Parameters"))
        #expect(!source.contains("public var parameters: Parameters = Parameters()"))
        #expect(source.contains("public var body: AccessibilityDeclarationUpdateRequest"))
        #expect(source.contains("urlRequest?.httpBody = try JSONEncoder().encode(parameters.body)"))
    }

    @Test
    func generatesDeleteEndpointWithoutParameters() throws {
        let file = try #require(
            try makeGenerator().sourceFiles().first { $0.name == "AccessibilityDeclarationsDeleteInstance" })

        let source = file.render()
        #expect(source.contains("public typealias Response = Void"))
        #expect(source.contains("public typealias Parameters = Never"))
        #expect(!source.contains("public var parameters"))
        #expect(source.contains("public init(id: String) {"))
        #expect(source.contains("case 204:\n            return"))
    }

    @Test
    func generatesDataResponse() throws {
        let file = try #require(try makeGenerator().sourceFiles().first { $0.name == "FinanceReportsGetCollection" })

        let source = file.render()
        #expect(source.contains("public typealias Response = Data"))
        #expect(source.contains("case 200:\n            return data"))
    }

    @Test
    func skipsUnclassifiedPaths() throws {
        let document = SchemaFixture.document()
        var paths = makePathAssignments(document).paths
        paths["/v1/financeReports"] = PathAssignments.Assignment(module: "Unclassified", rule: "unclassified")
        let generator = EndpointGenerator(
            document: document,
            pathAssignments: PathAssignments(paths: paths),
            schemaAssignments: makeSchemaAssignments(document),
        )

        let files = try generator.sourceFiles()
        #expect(files.count == 6)
        #expect(!files.contains { $0.path == "/v1/financeReports" })
    }

    @Test
    func failsForMissingPathAssignment() {
        let document = SchemaFixture.document()
        var paths = makePathAssignments(document).paths
        paths.removeValue(forKey: "/v1/nominations")
        let generator = EndpointGenerator(
            document: document,
            pathAssignments: PathAssignments(paths: paths),
            schemaAssignments: makeSchemaAssignments(document),
        )

        #expect(throws: EndpointGenerationError.self) {
            try generator.sourceFiles()
        }
    }

    @Test
    func writesEndpointIntoAssignedModule() throws {
        let output = FileManager.default.temporaryDirectory
            .appending(path: "EndpointGeneratorTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: output) }

        let url = try makeGenerator()
            .sourceFiles()
            .first { $0.name == "AccessibilityDeclarationsGetInstance" }!
            .write(to: output)

        #expect(
            url
                == output
                .appending(path: "Sources")
                .appending(path: "AppStoreConnectKit_Apps")
                .appending(path: "Paths")
                .appending(path: "AccessibilityDeclarationsGetInstance.swift")
        )
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    private static let expectedActorsEndpointSource = #"""
        import Foundation
        #if canImport(FoundationNetworking)
        import FoundationNetworking
        #endif
        import AppStoreConnectKitRuntime
        import AppStoreConnectKit_Core

        public struct ActorsGetCollection: Endpoint {
            public typealias Response = ActorsResponse

            public var path: String {
                return "/v1/actors"
            }

            public var parameters: Parameters

            public init(parameters: Parameters) {
                self.parameters = parameters
            }

            public func request(with baseURL: URL) throws -> URLRequest? {
                var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: true)
                components?.path = path
                components?.queryItems = [
                    URLQueryItem(name: "filter[id]", value: parameters.filter[.id].joined(separator: ",")),
                    URLQueryItem(name: "fields[actors]", value: parameters.fields[.actors]?.map(\.rawValue).joined(separator: ",")),
                    URLQueryItem(name: "limit", value: parameters.limit.map { String($0) }),
                ].filter { $0.value != nil }
                if components?.queryItems?.isEmpty ?? false {
                    components?.queryItems = nil
                }
                var urlRequest = components?.url.map { URLRequest(url: $0) }
                urlRequest?.httpMethod = "GET"
                return urlRequest
            }

            /// - 200: List of Actors
            /// - 400: Parameter error(s)
            /// - 401: Unauthorized error(s)
            /// - 403: Forbidden error
            /// - 429: Rate limit exceeded error
            public static func response(from data: Data, urlResponse: HTTPURLResponse) throws -> Response {
                let decoder = JSONDecoder()
                switch urlResponse.statusCode {
                case 200:
                    return try decoder.decode(ActorsResponse.self, from: data)
                case 400, 401, 403, 429:
                    throw try decoder.decode(ErrorResponse.self, from: data)
                default:
                    throw try decoder.decode(ErrorResponse.self, from: data)
                }
            }

            public struct Parameters: Hashable, Sendable {
                public var filter: Filter = Filter()

                public var fields: Fields = Fields()

                /// maximum resources per page
                public var limit: Int?

                public init(limit: Int? = nil) {
                    self.limit = limit
                }

                public struct Filter: Hashable, Sendable {
                    public subscript<T: Hashable & Sendable>(_ relation: RelationKey<Filter, T>) -> T {
                        get { values[relation.relation] }
                        set { values[relation.relation] = newValue }
                    }

                    private var values = RelationValues()
                }

                public struct Fields: Hashable, Sendable {
                    public subscript<T: Hashable & Sendable>(_ relation: RelationKey<Fields, T>) -> T {
                        get { values[relation.relation] }
                        set { values[relation.relation] = newValue }
                    }

                    private var values = RelationValues()
                }

                public struct FieldsActors: Hashable, Codable, RawRepresentable, CustomStringConvertible, Sendable {
                    public static var actorType: Self { Self(rawValue: "actorType") }
                    public static var userFirstName: Self { Self(rawValue: "userFirstName") }
                    public static var userLastName: Self { Self(rawValue: "userLastName") }
                    public static var userEmail: Self { Self(rawValue: "userEmail") }
                    public static var apiKeyId: Self { Self(rawValue: "apiKeyId") }
                    public var description: String { return rawValue }
                    public var rawValue: String
                    public init(rawValue: String) {
                        self.rawValue = rawValue
                    }
                }
            }
        }

        extension RelationKey where Group == ActorsGetCollection.Parameters.Filter {
            /// filter by id(s)
            public static var id: RelationKey<ActorsGetCollection.Parameters.Filter, [String]> {
                .init(Relation(key: "filter[id]"))
            }
        }

        extension RelationKey where Group == ActorsGetCollection.Parameters.Fields {
            /// the fields to include for returned resources of type actors
            public static var actors: RelationKey<ActorsGetCollection.Parameters.Fields, [ActorsGetCollection.Parameters.FieldsActors]?> {
                .init(Relation(key: "fields[actors]"))
            }
        }

        """#

    private func makeGenerator() -> EndpointGenerator {
        let document = SchemaFixture.document()
        return EndpointGenerator(
            document: document,
            pathAssignments: makePathAssignments(document),
            schemaAssignments: makeSchemaAssignments(document),
        )
    }

    private func makePathAssignments(_ document: OpenAPIDocument) -> PathAssignments {
        var paths: [String: PathAssignments.Assignment] = [:]
        for (path, _) in document.paths ?? [:] {
            paths[path] = PathAssignments.Assignment(module: "AppStoreConnectKit_Apps")
        }
        return PathAssignments(paths: paths)
    }

    private func makeSchemaAssignments(_ document: OpenAPIDocument) -> SchemaAssignments {
        var schemas: [String: SchemaAssignments.Assignment] = [:]
        for (name, _) in document.components?.schemas ?? [:] {
            schemas[name] = SchemaAssignments.Assignment(module: "AppStoreConnectKit_Core")
        }
        return SchemaAssignments(schemas: schemas)
    }
}
