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
        public let upstream: Upstream

        public let transform: (Upstream.Output) throws -> Output?

        public init(
            upstream: Upstream,
            transform: @escaping (Upstream.Output) throws -> Output?
        ) {
            self.upstream = upstream
            self.transform = transform
        }
    }
}

extension Publishers.TryCompactMap {
    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Input == Output, Downstream.Failure == any Failure {
        upstream.subscribe(Inner(downstream: subscriber, filter: transform))
    }
}
