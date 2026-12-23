extension Publishers.TryCompactMap {
    final class Inner<Downstream: Subscriber>: FilterProducer<
        Downstream,
        Upstream.Output,
        Output,
        Upstream.Failure,
        (Upstream.Output) throws -> Output?
    >
    where Downstream.Failure == any Swift.Error, Downstream.Input == Output {
        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Output?, any Swift.Error> {
            do throws(any Swift.Error) {
                return try .continue(filter(newValue))
            } catch {
                return .failure(error)
            }
        }

        override var description: String { return "TryCompactMap" }
    }
}
