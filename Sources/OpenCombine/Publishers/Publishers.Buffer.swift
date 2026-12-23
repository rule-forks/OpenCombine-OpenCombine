#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public struct Buffer<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let size: Int

        public let prefetch: Publishers.PrefetchStrategy

        public let whenFull: Publishers.BufferingStrategy<Failure>

        public init(
            upstream: Upstream,
            size: Int,
            prefetch: Publishers.PrefetchStrategy,
            whenFull: Publishers.BufferingStrategy<Failure>
        ) {
            self.upstream = upstream
            self.size = size
            self.prefetch = prefetch
            self.whenFull = whenFull
        }
    }
}

extension Publishers.Buffer {
    public typealias Output = Upstream.Output

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Input == Output, Downstream.Failure == Failure {
        let inner = Inner(
            downstream: subscriber,
            size: size,
            prefetch: prefetch,
            whenFull: whenFull
        )
        upstream.subscribe(inner)
    }
}
