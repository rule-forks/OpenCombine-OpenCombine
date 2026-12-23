extension Publishers {

    public struct TryReduce<Upstream: Publisher, Output>: Publisher {

        public typealias Failure = Swift.Error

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
}

extension Publishers.TryReduce {
    private final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output,
        Output,
        Upstream.Failure,
        (Output, Upstream.Output) throws -> Output
    >
    where Downstream.Input == Output, Downstream.Failure == any Swift.Error {
        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            do throws(any Swift.Error) {
                guard let partial = result else {
                    preconditionFailure("TryReduce has no initial result")
                }
                result = try reduce(partial, newValue)
                return .continue
            } catch {
                return .failure(error)
            }
        }

        override var description: String { return "TryReduce" }
    }
}
