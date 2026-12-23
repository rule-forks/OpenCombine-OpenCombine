extension Publishers {

    public struct TryPrefixWhile<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Upstream.Output) throws -> Bool

        public init(
            upstream: Upstream,
            predicate: @escaping (Upstream.Output) throws -> Bool
        ) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.TryPrefixWhile {
    public typealias Output = Upstream.Output

    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Upstream.Output == Downstream.Input, Downstream.Failure == any Swift.Error {
        upstream.subscribe(Inner(downstream: subscriber, filter: predicate))
    }
}
