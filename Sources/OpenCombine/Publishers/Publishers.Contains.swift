extension Publisher where Output: Equatable {

    public func contains(_ output: Output) -> Publishers.Contains<Self> {
        return .init(upstream: self, output: output)
    }
}

extension Publisher {

    public func contains(
        where predicate: @escaping (Output) -> Bool
    ) -> Publishers.ContainsWhere<Self> {
        return .init(upstream: self, predicate: predicate)
    }

    public func tryContains(
        where predicate: @escaping (Output) throws -> Bool
    ) -> Publishers.TryContainsWhere<Self> {
        return .init(upstream: self, predicate: predicate)
    }
}

extension Publishers {

    public struct Contains<Upstream: Publisher>: Publisher
    where Upstream.Output: Equatable {
        public let upstream: Upstream

        public let output: Upstream.Output

        public init(upstream: Upstream, output: Upstream.Output) {
            self.upstream = upstream
            self.output = output
        }
    }

}

extension Publishers.Contains {
    public typealias Output = Bool

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Upstream.Failure == Downstream.Failure, Downstream.Input == Bool {
        upstream.subscribe(Inner(downstream: subscriber, output: output))
    }
}

extension Publishers.Contains {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<Downstream, Upstream.Output, Bool, Upstream.Failure, Void>
    where Upstream.Failure == Downstream.Failure, Downstream.Input == Bool {
        private let output: Upstream.Output

        fileprivate init(downstream: Downstream, output: Upstream.Output) {
            self.output = output
            super.init(downstream: downstream, initial: false, reduce: ())
        }

        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            if newValue == output {
                result = true
                return .finished
            }

            return .continue
        }

        override var description: String { return "Contains" }
    }
}

extension Publishers.Contains: Equatable where Upstream: Equatable {}
