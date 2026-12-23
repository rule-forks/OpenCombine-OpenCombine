#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

#if WASI
    internal struct __UnfairLock {  // swiftlint:disable:this type_name
    }

    extension __UnfairLock {
        internal static func allocate() -> UnfairLock { return .init() }
        internal func lock() {}
        internal func unlock() {}
        internal func assertOwner() {}
        internal func deallocate() {}
    }
#endif

internal typealias UnfairLock = __UnfairLock
internal typealias UnfairRecursiveLock = __UnfairRecursiveLock
