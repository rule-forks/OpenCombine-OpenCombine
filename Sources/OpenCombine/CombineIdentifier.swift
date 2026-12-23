#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

#if WASI
    private var __identifier: UInt64 = 0

    internal func __nextCombineIdentifier() -> UInt64 {
        defer { __identifier += 1 }
        return __identifier
    }
#endif

public struct CombineIdentifier: Hashable, CustomStringConvertible, Sendable {

    private let rawValue: UInt64

    public init() {
        rawValue = __nextCombineIdentifier()
    }

    public init(_ obj: AnyObject) {
        rawValue = UInt64(UInt(bitPattern: ObjectIdentifier(obj)))
    }
}

extension CombineIdentifier {

    public var description: String {
        return "0x\(String(rawValue, radix: 16))"
    }
}
