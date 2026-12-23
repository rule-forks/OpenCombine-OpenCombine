extension Publishers.TryRemoveDuplicates {
    final class Inner<Downstream: Subscriber>: FilterProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        (Output, Output) throws -> Bool
    >
    where Downstream.Input == Upstream.Output, Downstream.Failure == any Swift.Error {
        private var last: Upstream.Output?

        override func receive(
            newValue: Input
        ) -> PartialCompletion<Upstream.Output?, Downstream.Failure> {
            let last = self.last
            self.last = newValue
            return last.map {
                do throws(any Swift.Error) {
                    return try filter($0, newValue)
                        ? .continue(nil)
                        : .continue(newValue)
                } catch {
                    return .failure(error)
                }
            } ?? .continue(newValue)
        }

        override var description: String { return "TryRemoveDuplicates" }

        override var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("last", last as Any),
            ]
            return Mirror(self, children: children)
        }
    }
}
