import SwiftSyntax
import Testing
@testable import AppStoreConnectKitGen

@Suite
struct SwiftTypeTests {
    @Test
    func rendersPrimitiveTypes() {
        #expect(SwiftType.string.syntax.description == "String")
        #expect(SwiftType.integer.syntax.description == "Int")
        #expect(SwiftType.number.syntax.description == "Double")
        #expect(SwiftType.boolean.syntax.description == "Bool")
        #expect(SwiftType.data.syntax.description == "Data")
        #expect(SwiftType.any.syntax.description == "Data")
        #expect(SwiftType.url.syntax.description == "URL")
        #expect(SwiftType.link.syntax.description == "Link")
    }

    @Test
    func rendersContainerTypes() {
        let type = SwiftType.optional(.dictionary(.array(.reference("App"))))
        #expect(type.syntax.description == "[String: [App]]?", "actual: \(type.syntax.description)")
    }

    @Test
    func rendersEscapedTypeNames() {
        #expect(SwiftType.reference("Type").syntax.description == "`Type`")
    }

    @Test
    func optionalizedDoesNotDoubleOptionals() {
        #expect(SwiftType.string.optionalized.syntax.description == "String?")
        #expect(SwiftType.string.optionalized.optionalized.syntax.description == "String?")
        #expect(SwiftType.string.optionalized.isOptional)
        #expect(!SwiftType.string.isOptional)
    }

    @Test
    func caseNames() {
        #expect(SwiftType.reference("AlternativeDistributionPackage").caseName == "alternativeDistributionPackage")
        #expect(SwiftType.array(.string).caseName == "values")
        #expect(SwiftType.optional(.integer).caseName == "integer")
        #expect(SwiftType.link.caseName == "link")
    }
}
