extension Publisher {

    public func collect() -> Publishers.Collect<Self> {
        return .init(upstream: self)
    }
}

extension Publishers {

    public struct Collect<Upstream: Publisher>: Publisher {

        public typealias Output = [Upstream.Output]

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public init(upstream: Upstream) {
            self.upstream = upstream
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Failure == Downstream.Failure,
            Downstream.Input == [Upstream.Output]
        {
            upstream.subscribe(Inner(downstream: subscriber))
        }
    }
}

extension Publishers.Collect: Equatable where Upstream: Equatable {}

extension Publishers.Collect {
    private final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output,
        [Upstream.Output],
        Upstream.Failure,
        Void
    >
    where
        Downstream.Input == [Upstream.Output],
        Downstream.Failure == Upstream.Failure
    {
        fileprivate init(downstream: Downstream) {
            super.init(downstream: downstream, initial: [], reduce: ())
        }

        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            guard result != nil else {
                preconditionFailure("Collect has no initial result")
            }
            result?.append(newValue)
            return .continue
        }

        override var description: String {
            return "Collect"
        }

        override var customMirror: Mirror {
            guard let result else {
                preconditionFailure("Collect has no initial result")
            }
            let children: CollectionOfOne<Mirror.Child> = .init(("count", result.count))
            return Mirror(self, children: children)
        }
    }
}
