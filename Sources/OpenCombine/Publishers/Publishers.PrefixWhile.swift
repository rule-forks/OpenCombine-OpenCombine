extension Publisher {

    public func prefix(
        while predicate: @escaping (Output) -> Bool
    ) -> Publishers.PrefixWhile<Self> {
        return .init(upstream: self, predicate: predicate)
    }

    public func tryPrefix(
        while predicate: @escaping (Output) throws -> Bool
    ) -> Publishers.TryPrefixWhile<Self> {
        return .init(upstream: self, predicate: predicate)
    }
}

extension Publishers {

    public struct PrefixWhile<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Upstream.Output) -> Bool

        public init(upstream: Upstream, predicate: @escaping (Upstream.Output) -> Bool) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.PrefixWhile {
    public typealias Output = Upstream.Output

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where
        Upstream.Failure == Downstream.Failure,
        Upstream.Output == Downstream.Input
    {
        upstream.subscribe(Inner(downstream: subscriber, filter: predicate))
    }
}
