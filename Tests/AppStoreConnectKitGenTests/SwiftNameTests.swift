import Testing
@testable import AppStoreConnectKitGen

@Suite
struct SwiftNameTests {
    @Test
    func typeNames() {
        #expect(SwiftName.typeName(from: "deviceFamily") == "DeviceFamily")
        #expect(SwiftName.typeName(from: "device-family") == "DeviceFamily")
        #expect(SwiftName.typeName(from: "URL") == "URL")
    }

    @Test
    func propertyNames() {
        #expect(SwiftName.propertyName(from: "id") == "id")
        #expect(SwiftName.propertyName(from: "deviceFamily") == "deviceFamily")
        #expect(SwiftName.propertyName(from: "device-family") == "deviceFamily")
        #expect(SwiftName.propertyName(from: "1stValue") == "_1stValue")
    }

    @Test
    func caseNames() {
        #expect(SwiftName.caseName(from: "apps") == "apps")
        #expect(SwiftName.caseName(from: "MAC_OS") == "macOS")
        #expect(SwiftName.caseName(from: "IOS") == "iOS")
        #expect(SwiftName.caseName(from: "ONE_TIME_SNAPSHOT") == "oneTimeSnapshot")
        #expect(SwiftName.caseName(from: "accessibilityDeclarations") == "accessibilityDeclarations")
        #expect(SwiftName.caseName(from: "-1") == "_1Desc")
    }

    @Test
    func escapesKeywords() {
        #expect(SwiftName.escaped("self") == "`self`")
        #expect(SwiftName.escaped("Type") == "`Type`")
        #expect(SwiftName.escaped("id") == "id")
    }
}
