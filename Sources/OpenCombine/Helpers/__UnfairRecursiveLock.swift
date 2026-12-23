#if WASI
    internal struct __UnfairRecursiveLock {  // swiftlint:disable:this type_name
    }

    extension __UnfairRecursiveLock {
        internal static func allocate() -> UnfairRecursiveLock { return .init() }
        internal func lock() {}
        internal func unlock() {}
        internal func deallocate() {}
    }
#endif
