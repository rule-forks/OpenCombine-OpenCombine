#if canImport(_Concurrency) && compiler(>=5.5)
    public import _Concurrency
#endif
#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

#if canImport(_Concurrency) && compiler(>=5.5) || compiler(>=5.5.1)
    extension Publisher where Failure == Never {

        @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
        public var values: AsyncPublisher<Self> {
            return .init(self)
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    public struct AsyncPublisher<Upstream: Publisher>: AsyncSequence
    where Upstream.Failure == Never {
        private let publisher: Upstream

        public init(_ publisher: Upstream) {
            self.publisher = publisher
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncPublisher {
        public typealias Element = Upstream.Output

        public typealias AsyncIterator = Iterator

        public func makeAsyncIterator() -> Iterator {
            let inner = Iterator.Inner()
            publisher.subscribe(inner)
            return Iterator(inner: inner)
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension Sequence {
        func resumeAllWithNil<Output, Failure: Swift.Error>()
        where Element == UnsafeContinuation<Output?, Failure> {
            for unsafe continuation in self {
                unsafe continuation.resume(returning: nil)
            }
        }
    }
#endif
