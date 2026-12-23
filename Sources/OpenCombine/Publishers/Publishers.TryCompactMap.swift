extension Publishers.TryCompactMap {

    public func compactMap<ElementOfResult>(
        _ transform: @escaping (Output) throws -> ElementOfResult?
    ) -> Publishers.TryCompactMap<Upstream, ElementOfResult> {
        return .init(
            upstream: upstream,
            transform: { try self.transform($0).flatMap(transform) }
        )
    }
}

extension Publishers {

    public struct TryCompactMap<Upstream: Publisher, Output>: Publisher {

        public typealias Failure = Swift.Error

        public let upstream: Upstream

        public let transform: (Upstream.Output) throws -> Output?

        public init(
            upstream: Upstream,
            transform: @escaping (Upstream.Output) throws -> Output?
        ) {
            self.upstream = upstream
            self.transform = transform
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Output, Downstream.Failure == any Failure {
            upstream.subscribe(Inner(downstream: subscriber, filter: transform))
        }
    }
}

extension Publishers.TryCompactMap {
    private final class Inner<Downstream: Subscriber>: FilterProducer<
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
