#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

#if WASI
    internal struct __UnfairLock {  // swiftlint:disable:this type_name
    }

    internal struct __UnfairRecursiveLock {  // swiftlint:disable:this type_name
    }

    extension __UnfairLock {
        internal static func allocate() -> UnfairLock { return .init() }
        internal func lock() {}
        internal func unlock() {}
        internal func assertOwner() {}
        internal func deallocate() {}
    }

    extension __UnfairRecursiveLock {
        internal static func allocate() -> UnfairRecursiveLock { return .init() }
        internal func lock() {}
        internal func unlock() {}
        internal func deallocate() {}
    }
#endif

internal typealias UnfairLock = __UnfairLock
internal typealias UnfairRecursiveLock = __UnfairRecursiveLock
