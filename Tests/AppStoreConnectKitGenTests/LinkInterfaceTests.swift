import Foundation
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct LinkInterfaceTests {
    @Test
    func rendersLinkInterface() {
        let source = LinkInterface.render()

        #expect(source.contains("public struct Link: Hashable, Codable, Sendable, CustomStringConvertible {"))
        #expect(source.contains("public var url: URL"))
        #expect(source.contains("public init?(string: String)"))
        #expect(source.contains("public init(from decoder: any Decoder) throws"))
        #expect(source.contains("public func encode(to encoder: any Encoder) throws"))
    }

    @Test
    func writesLinkInterfaceToCoreModule() throws {
        let output = FileManager.default.temporaryDirectory
            .appending(path: "LinkInterfaceTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: output) }

        let url = try LinkInterface.write(to: output)

        #expect(
            url
                == output
                .appending(path: "Sources")
                .appending(path: "AppStoreConnectKit_Core")
                .appending(path: "Link.swift")
        )
        #expect(FileManager.default.fileExists(atPath: url.path))
    }
}
