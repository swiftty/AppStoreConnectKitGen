public import protocol Swift::Decodable
public import protocol Swift::Decoder

extension KeyValuePairs: @retroactive Swift::Decodable
where Key: CodingKeyRepresentable & Hashable & Swift::Decodable, Value: Swift::Decodable {

    public init(from decoder: any Decoder) throws {
        let dict = try [Key: Value].init(from: decoder)

        let f = unsafeBitCast(
            KeyValuePairs<Key, Value>.init(dictionaryLiteral:) as ((Key, Value)...) -> KeyValuePairs<Key, Value>,
            to: (([(Key, Value)]) -> KeyValuePairs<Key, Value>).self,
        )

        self = f(Array(dict))
    }
}

extension KeyValuePairs where Key: Equatable {
    subscript(key: Key) -> Value? {
        first(where: { $0.key == key })?.value
    }
}
