public protocol TopLevelDecoder {

    associatedtype Input

    func decode<DecodablyType: Decodable>(
        _ type: DecodablyType.Type,
        from: Input
    ) throws -> DecodablyType
}
