#if canImport(_Concurrency) && compiler(>=5.5) || compiler(>=5.5.1)
    #if canImport(_Concurrency) && compiler(>=5.5)
        public import _Concurrency
    #endif
    #if canImport(OpenCombine_Helpers_Shims)
        import OpenCombine_Helpers_Shims
    #endif

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncPublisher {
        public struct Iterator: AsyncIteratorProtocol {
            let inner: Inner
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncPublisher.Iterator {
        public typealias Element = Upstream.Output

        @concurrent public mutating func next() async -> Element? {
            return await withTaskCancellationHandler(
                operation: { [inner] in await inner.next() },
                onCancel: { [inner] in inner.cancel() }
            )
        }
    }
#endif
