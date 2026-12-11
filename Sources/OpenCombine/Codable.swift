public protocol TopLevelDecoder {

    associatedtype Input

    func decode<DecodablyType: Decodable>(
        _ type: DecodablyType.Type,
        from: Input
    ) throws -> DecodablyType
}

public protocol TopLevelEncoder {

    associatedtype Output

    func encode<EncodableType: Encodable>(_ value: EncodableType) throws -> Output
}
