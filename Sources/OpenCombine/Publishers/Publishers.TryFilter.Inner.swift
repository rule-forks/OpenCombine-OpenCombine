extension Publishers.TryFilter {
    final class Inner<Downstream: Subscriber>: FilterProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        (Upstream.Output) throws -> Bool
    >
    where Downstream.Input == Upstream.Output, Downstream.Failure == any Swift.Error {
        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Upstream.Output?, any Swift.Error> {
            do throws(any Swift.Error) {
                return try filter(newValue) ? .continue(newValue) : .continue(nil)
            } catch {
                return .failure(error)
            }
        }

        override var description: String { return "TryFilter" }
    }
}
