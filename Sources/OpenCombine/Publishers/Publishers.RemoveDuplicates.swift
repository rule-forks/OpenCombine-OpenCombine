extension Publisher where Output: Equatable {

    public func removeDuplicates() -> Publishers.RemoveDuplicates<Self> {
        return removeDuplicates(by: ==)
    }
}

extension Publisher {

    public func removeDuplicates(
        by predicate: @escaping (Output, Output) -> Bool
    ) -> Publishers.RemoveDuplicates<Self> {
        return .init(upstream: self, predicate: predicate)
    }

    public func tryRemoveDuplicates(
        by predicate: @escaping (Output, Output) throws -> Bool
    ) -> Publishers.TryRemoveDuplicates<Self> {
        return .init(upstream: self, predicate: predicate)
    }
}

extension Publishers {

    public struct RemoveDuplicates<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Output, Output) -> Bool

        public init(upstream: Upstream, predicate: @escaping (Output, Output) -> Bool) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.RemoveDuplicates {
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
