extension Publishers.Reduce {
    final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output,
        Output,
        Upstream.Failure,
        (Output, Upstream.Output) -> Output
    >
    where Downstream.Input == Output, Upstream.Failure == Downstream.Failure {
        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            guard let partial = result else {
                preconditionFailure("Reduce has no initial result")
            }
            result = reduce(partial, newValue)
            return .continue
        }

        override var description: String { return "Reduce" }
    }
}
