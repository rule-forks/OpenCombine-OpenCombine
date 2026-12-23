extension Publishers {

    public struct LastWhere<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Upstream.Output) -> Bool

        public init(upstream: Upstream, predicate: @escaping (Output) -> Bool) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.LastWhere {
    public typealias Output = Upstream.Output

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Failure == Downstream.Failure, Output == Downstream.Input {
        upstream.subscribe(Inner(downstream: subscriber, predicate: predicate))
    }
}

extension Publishers.LastWhere {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        (Upstream.Output) -> Bool
    >
    where Upstream.Output == Downstream.Input, Upstream.Failure == Downstream.Failure {
        fileprivate init(
            downstream: Downstream,
            predicate: @escaping (Upstream.Output) -> Bool
        ) {
            super.init(downstream: downstream, initial: nil, reduce: predicate)
        }

        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            if reduce(newValue) {
                result = newValue
            }
            return .continue
        }

        override var description: String { return "LastWhere" }
    }
}
