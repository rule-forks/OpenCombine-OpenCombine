extension Publishers {

    public struct TryReduce<Upstream: Publisher, Output>: Publisher {
        public let upstream: Upstream

        public let initial: Output

        public let nextPartialResult: (Output, Upstream.Output) throws -> Output

        public init(
            upstream: Upstream,
            initial: Output,
            nextPartialResult: @escaping (Output, Upstream.Output) throws -> Output
        ) {
            self.upstream = upstream
            self.initial = initial
            self.nextPartialResult = nextPartialResult
        }
    }
}

extension Publishers.TryReduce {
    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Output == Downstream.Input, Downstream.Failure == any Swift.Error {
        let inner = Inner(
            downstream: subscriber,
            initial: initial,
            reduce: nextPartialResult
        )
        upstream.subscribe(inner)
    }
}
