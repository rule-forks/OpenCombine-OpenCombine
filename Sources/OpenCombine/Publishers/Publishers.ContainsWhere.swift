extension Publishers {

    public struct ContainsWhere<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Upstream.Output) -> Bool

        public init(upstream: Upstream, predicate: @escaping (Upstream.Output) -> Bool) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.ContainsWhere {
    public typealias Output = Bool

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Upstream.Failure == Downstream.Failure, Downstream.Input == Bool {
        upstream.subscribe(Inner(downstream: subscriber, predicate: predicate))
    }
}

extension Publishers.ContainsWhere {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output, Bool,
        Upstream.Failure,
        (Upstream.Output) -> Bool
    >
    where Upstream.Failure == Downstream.Failure, Downstream.Input == Bool {
        fileprivate init(
            downstream: Downstream,
            predicate: @escaping (Upstream.Output) -> Bool
        ) {
            super.init(downstream: downstream, initial: false, reduce: predicate)
        }

        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            if reduce(newValue) {
                result = true
                return .finished
            }

            return .continue
        }

        override var description: String { return "ContainsWhere" }
    }
}
