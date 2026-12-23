extension Publishers.PrefixWhile {
    final class Inner<Downstream: Subscriber>: FilterProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        (Upstream.Output) -> Bool
    >
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        override func receive(
            newValue: Input
        ) -> PartialCompletion<Upstream.Output?, Downstream.Failure> {
            return filter(newValue) ? .continue(newValue) : .finished
        }

        override var description: String { return "PrefixWhile" }
    }
}

extension Publishers.PrefixWhile.Inner {
    typealias Input = Upstream.Output

    typealias Failure = Upstream.Failure
}
