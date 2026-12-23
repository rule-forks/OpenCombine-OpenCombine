extension Publishers {

    public struct TryPrefixWhile<Upstream: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Swift.Error

        public let upstream: Upstream

        public let predicate: (Upstream.Output) throws -> Bool

        public init(
            upstream: Upstream,
            predicate: @escaping (Upstream.Output) throws -> Bool
        ) {
            self.upstream = upstream
            self.predicate = predicate
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Upstream.Output == Downstream.Input, Downstream.Failure == any Swift.Error {
            upstream.subscribe(Inner(downstream: subscriber, filter: predicate))
        }
    }
}

extension Publishers.TryPrefixWhile {
    private final class Inner<Downstream: Subscriber>: FilterProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        (Upstream.Output) throws -> Bool
    >
    where Downstream.Input == Upstream.Output, Downstream.Failure == any Swift.Error {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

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
