extension Publishers.TryPrefixWhile {
    final class Inner<Downstream: Subscriber>: FilterProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        (Upstream.Output) throws -> Bool
    >
    where Downstream.Input == Upstream.Output, Downstream.Failure == any Swift.Error {
        override func receive(
            newValue: Input
        ) -> PartialCompletion<Upstream.Output?, Downstream.Failure> {
            do throws(any Swift.Error) {
                return try filter(newValue) ? .continue(newValue) : .finished
            } catch {
                return .failure(error)
            }
        }

        override var description: String { return "TryPrefixWhile" }
    }
}

extension Publishers.TryPrefixWhile.Inner {
    typealias Input = Upstream.Output

    typealias Failure = Upstream.Failure
}
