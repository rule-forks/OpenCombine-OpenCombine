extension Publisher {

    public func first() -> Publishers.First<Self> {
        return .init(upstream: self)
    }

    public func first(
        where predicate: @escaping (Output) -> Bool
    ) -> Publishers.FirstWhere<Self> {
        return .init(upstream: self, predicate: predicate)
    }

    public func tryFirst(
        where predicate: @escaping (Output) throws -> Bool
    ) -> Publishers.TryFirstWhere<Self> {
        return .init(upstream: self, predicate: predicate)
    }
}

extension Publishers {

    public struct First<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public init(upstream: Upstream) {
            self.upstream = upstream
        }
    }

}

extension Publishers.First {
    public typealias Output = Upstream.Output

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Failure == Downstream.Failure, Output == Downstream.Input {
        upstream.subscribe(Inner(downstream: subscriber))
    }
}

extension Publishers.First: Equatable where Upstream: Equatable {}

extension Publishers.First {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        Void
    >
    where
        Upstream.Output == Downstream.Input,
        Upstream.Failure == Downstream.Failure
    {
        fileprivate init(downstream: Downstream) {
            super.init(downstream: downstream, initial: nil, reduce: ())
        }

        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            result = newValue
            return .finished
        }

        override var description: String { return "First" }
    }
}
