extension Publishers {

    public struct FirstWhere<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Output) -> Bool

        public init(upstream: Upstream, predicate: @escaping (Output) -> Bool) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.FirstWhere {
    public typealias Output = Upstream.Output

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Failure == Downstream.Failure, Output == Downstream.Input {
        upstream.subscribe(Inner(downstream: subscriber, predicate: predicate))
    }
}

extension Publishers.FirstWhere {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<Downstream, Output, Output, Failure, (Output) -> Bool>
    where
        Upstream.Output == Downstream.Input,
        Upstream.Failure == Downstream.Failure
    {
        fileprivate init(downstream: Downstream, predicate: @escaping (Output) -> Bool) {
            super.init(downstream: downstream, initial: nil, reduce: predicate)
        }

        override func receive(
            newValue: Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            guard reduce(newValue) else {
                return .continue
            }
            result = newValue
            return .finished
        }

        override var description: String { return "TryFirst" }
    }
}
