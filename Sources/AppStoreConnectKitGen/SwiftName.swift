/// Formats JSON keys and OpenAPI values as Swift identifiers.
enum SwiftName {
    /// Identifiers that are escaped with backticks when used in source.
    ///
    /// `Type` is included because resource `type` properties are mapped to a
    /// nested ``Type`` declaration, matching the existing generated package.
    static let reserved: Set<String> = [
        "Self", "Type",
        "any", "as", "associatedtype", "actor", "async", "await",
        "borrowing", "break",
        "case", "catch", "class", "consuming", "continue",
        "default", "defer", "deinit", "distributed", "do",
        "else", "enum", "extension",
        "fallthrough", "false", "fileprivate", "final", "for", "func",
        "guard",
        "if", "import", "in", "indirect", "init", "inout", "internal", "is", "isolated",
        "lazy", "let",
        "macro",
        "nil", "nonisolated",
        "open", "operator", "optional",
        "package", "private", "protocol", "public",
        "repeat", "required", "rethrows", "return",
        "self", "sending", "some", "static", "struct", "subscript", "super", "switch",
        "throw", "throws", "true", "try", "typealias",
        "unowned",
        "var",
        "weak", "where", "while",
    ]

    /// Escapes `name` with backticks when it is a reserved Swift identifier.
    static func escaped(_ name: String) -> String {
        reserved.contains(name) ? "`\(name)`" : name
    }

    /// The type name for a JSON key, e.g. `deviceFamily` -> `DeviceFamily`.
    static func typeName(from key: String) -> String {
        upperCamelCased(key)
    }

    /// The property name for a JSON key in lower camel case, e.g.
    /// `device-family` -> `deviceFamily`.
    static func propertyName(from key: String) -> String {
        var name = lowerCamelCased(key)
        if name.isEmpty {
            name = "value"
        }
        if name.first?.isNumber == true {
            name = "_" + name
        }
        return name
    }

    /// The enum case name for an OpenAPI enum value, e.g. `MAC_OS` -> `macOS`.
    static func caseName(from rawValue: String) -> String {
        var result = lowerCamelCased(rawValue)
        if rawValue.hasPrefix("-") {
            result += "Desc"
        }
        if result.isEmpty {
            result = "empty"
        }
        if result.first?.isNumber == true {
            result = "_" + result
        }
        return result
    }

    /// Lower camel cases `raw`, e.g. `alternativeDistributionPackages`.
    ///
    /// Values that are already camel cased are kept as is, so
    /// `accessibilityDeclarations` is not flattened to lowercase.
    static func lowerCamelCased(_ raw: String) -> String {
        let hasSeparators = raw.contains { !$0.isLetter && !$0.isNumber }
        let isAllUppercase = !raw.isEmpty && raw.allSatisfy { $0.isUppercase || $0.isNumber || $0 == "_" }
        guard hasSeparators || isAllUppercase else {
            return lowerFirst(raw)
        }

        let words =
            raw
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map { String($0) }
        guard !words.isEmpty else { return "value" }
        return
            words.enumerated()
            .map { camelized($0.element, firstWord: $0.offset == 0, capitalizesFirst: false) }
            .joined()
    }

    private static func upperCamelCased(_ raw: String) -> String {
        let words =
            raw
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map { String($0) }
        guard !words.isEmpty else { return "Value" }
        if words.count == 1 {
            return upperFirst(words[0])
        }
        return
            words
            .map { camelized($0, firstWord: false, capitalizesFirst: true) }
            .joined()
    }

    private static func upperFirst(_ value: String) -> String {
        guard let first = value.first else { return value }
        return first.uppercased() + value.dropFirst()
    }

    private static func lowerFirst(_ value: String) -> String {
        guard let first = value.first else { return value }
        return first.lowercased() + value.dropFirst()
    }

    private static let acronyms: [String: String] = [
        "api": "API",
        "id": "ID",
        "ios": "iOS",
        "macos": "macOS",
        "os": "OS",
        "tvos": "tvOS",
        "url": "URL",
        "urls": "URLs",
        "visionos": "visionOS",
        "watchos": "watchOS",
    ]

    private static func camelized(_ word: String, firstWord: Bool, capitalizesFirst: Bool) -> String {
        let normalized: String
        if word.allSatisfy({ $0.isUppercase || $0.isNumber }) {
            normalized = acronyms[word.lowercased()] ?? word.lowercased()
        } else if word.allSatisfy({ $0.isLowercase || $0.isNumber }) {
            normalized = acronyms[word] ?? word
        } else {
            normalized = word
        }
        guard firstWord else {
            return upperFirst(normalized)
        }
        return capitalizesFirst ? upperFirst(normalized) : lowerFirst(normalized)
    }
}
