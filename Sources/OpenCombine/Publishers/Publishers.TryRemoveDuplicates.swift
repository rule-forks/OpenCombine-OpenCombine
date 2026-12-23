extension Publishers {

    public struct TryRemoveDuplicates<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Output, Output) throws -> Bool

        public init(
            upstream: Upstream,
            predicate: @escaping (Output, Output) throws -> Bool
        ) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.TryRemoveDuplicates {
    public typealias Output = Upstream.Output

    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Upstream.Output == Downstream.Input, Downstream.Failure == any Swift.Error {
        upstream.subscribe(Inner(downstream: subscriber, filter: predicate))
    }
}
