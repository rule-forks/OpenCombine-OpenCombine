extension Publishers.TryReduce {
    final class Inner<Downstream: Subscriber>: ReduceProducer<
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
