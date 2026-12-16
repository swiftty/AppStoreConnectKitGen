import Foundation
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct RelationInterfaceTests {
    @Test
    func rendersSharedRelationTypes() {
        let source = RelationInterface.render()

        #expect(source.contains("public struct Relation<Value>: Hashable, Sendable {"))
        #expect(source.contains("public let key: String"))
        #expect(source.contains("public init(key: String) {"))
        #expect(source.contains("public func hash(into hasher: inout Hasher) {"))
        #expect(source.contains("hasher.combine(key)"))
        #expect(source.contains("public struct RelationKey<Group: Hashable, Value: Hashable>: Hashable, Sendable {"))
        #expect(source.contains("public let relation: Relation<Value>"))
        #expect(source.contains("public init(_ relation: Relation<Value>) {"))
        #expect(source.contains("public struct RelationValues: Hashable {"))
        #expect(source.contains("public subscript<T: Hashable & Sendable>(_ relation: Relation<T>) -> T {"))
        #expect(source.contains("extension RelationValues: @unchecked Sendable {"))
    }

    @Test
    func writesRelationIntoCoreModule() throws {
        let output = FileManager.default.temporaryDirectory
            .appending(path: "RelationInterfaceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: output) }

        let url = try RelationInterface.write(to: output)

        #expect(
            url
                == output
                .appending(path: "Sources")
                .appending(path: "AppStoreConnectKit_Core")
                .appending(path: "Relation.swift")
        )
        #expect(try String(contentsOf: url, encoding: .utf8) == RelationInterface.render())
    }
}
