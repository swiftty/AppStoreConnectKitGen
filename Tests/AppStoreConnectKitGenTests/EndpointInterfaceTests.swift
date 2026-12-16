import Foundation
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct EndpointInterfaceTests {
    @Test
    func rendersEndpointInterface() {
        #expect(EndpointInterface.render() == Self.expectedSource)
    }

    @Test
    func rendersEndpointInterfaceWithDocumentServer() {
        let baseURL = URL(string: "https://example.com/api/")!

        #expect(
            EndpointInterface.render(baseURL: baseURL)
                == Self.expectedSource.replacingOccurrences(
                    of: "https://api.appstoreconnect.apple.com/",
                    with: "https://example.com/api/",
                )
        )
    }

    @Test
    func writesEndpointInterfaceToCoreModule() throws {
        let outputPath = try makeOutputDirectory()
        defer { try? FileManager.default.removeItem(at: outputPath) }

        let url = try EndpointInterface.write(to: outputPath)

        #expect(
            url
                == outputPath
                .appending(path: "Sources")
                .appending(path: "AppStoreConnectKit_Core")
                .appending(path: "Endpoint.swift")
        )
        #expect(try String(contentsOf: url, encoding: .utf8) == Self.expectedSource)
    }

    @Test
    func writesEndpointInterfaceToSpecifiedModule() throws {
        let outputPath = try makeOutputDirectory()
        defer { try? FileManager.default.removeItem(at: outputPath) }

        let module = GeneratedModule("AppStoreConnectKit_Other")
        let url = try EndpointInterface.write(to: outputPath, in: module)

        #expect(
            url
                == outputPath
                .appending(path: "Sources")
                .appending(path: "AppStoreConnectKit_Other")
                .appending(path: "Endpoint.swift")
        )
    }

    private func makeOutputDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "EndpointInterfaceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static let expectedSource = """
        import Foundation
        #if canImport(FoundationNetworking)
        import FoundationNetworking
        #endif

        public protocol Endpoint {
            associatedtype Parameters
            associatedtype Response

            var path: String { get }
            var parameters: Parameters { get }

            func request(with baseURL: URL) throws -> URLRequest?
            static func response(from data: Data, urlResponse: HTTPURLResponse) throws -> Response
        }

        extension Endpoint {
            public func response(from data: Data, urlResponse: HTTPURLResponse) throws -> Response {
                try Self.response(from: data, urlResponse: urlResponse)
            }
        }

        extension Endpoint where Parameters == Never {
            public var parameters: Parameters { fatalError() }
        }

        extension URLRequest {
            public init?<E: Endpoint>(
                endpoint: E,
                baseURL: URL = URL(string: "https://api.appstoreconnect.apple.com/")!
            ) throws {
                guard let url = try endpoint.request(with: baseURL) else { return nil }
                self = url
            }
        }

        """
}
