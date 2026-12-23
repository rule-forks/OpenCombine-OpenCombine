public protocol TopLevelEncoder {

    associatedtype Output

    func encode<EncodableType: Encodable>(_ value: EncodableType) throws -> Output
}
