#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func collect(_ count: Int) -> Publishers.CollectByCount<Self> {
        return .init(upstream: self, count: count)
    }
}

extension Publishers {

    public struct CollectByCount<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let count: Int

        public init(upstream: Upstream, count: Int) {
            self.upstream = upstream
            self.count = count
        }
    }
}

extension Publishers.CollectByCount {
    public typealias Output = [Upstream.Output]

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Failure == Failure, Downstream.Input == Output {
        upstream.subscribe(Inner(downstream: subscriber, count: count))
    }
}

extension Publishers.CollectByCount: Equatable where Upstream: Equatable {}
