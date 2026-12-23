#if canImport(_Concurrency) && compiler(>=5.5)
    public import _Concurrency
#endif
#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

#if canImport(_Concurrency) && compiler(>=5.5) || compiler(>=5.5.1)
    extension Publisher {

        @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
        public var values: AsyncThrowingPublisher<Self> {
            return .init(self)
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    public struct AsyncThrowingPublisher<Upstream: Publisher>: AsyncSequence {
        private let publisher: Upstream

        public init(_ publisher: Upstream) {
            self.publisher = publisher
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncThrowingPublisher {
        public typealias Element = Upstream.Output

        public typealias AsyncIterator = Iterator

        public func makeAsyncIterator() -> Iterator {
            let inner = Iterator.Inner()
            publisher.subscribe(inner)
            return Iterator(inner: inner)
        }
    }

#endif
