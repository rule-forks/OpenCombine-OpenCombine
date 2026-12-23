extension Publisher {

    public func compactMap<ElementOfResult>(
        _ transform: @escaping (Output) -> ElementOfResult?
    ) -> Publishers.CompactMap<Self, ElementOfResult> {
        return .init(upstream: self, transform: transform)
    }

    public func tryCompactMap<ElementOfResult>(
        _ transform: @escaping (Output) throws -> ElementOfResult?
    ) -> Publishers.TryCompactMap<Self, ElementOfResult> {
        return .init(upstream: self, transform: transform)
    }
}

extension Publishers.CompactMap {

    public func compactMap<ElementOfResult>(
        _ transform: @escaping (Output) -> ElementOfResult?
    ) -> Publishers.CompactMap<Upstream, ElementOfResult> {
        return .init(
            upstream: upstream,
            transform: { self.transform($0).flatMap(transform) }
        )
    }

    public func map<ElementOfResult>(
        _ transform: @escaping (Output) -> ElementOfResult
    ) -> Publishers.CompactMap<Upstream, ElementOfResult> {
        return .init(
            upstream: upstream,
            transform: { self.transform($0).map(transform) }
        )
    }
}

extension Publishers {

    public struct CompactMap<Upstream: Publisher, Output>: Publisher {
        public let upstream: Upstream

        public let transform: (Upstream.Output) -> Output?

        public init(
            upstream: Upstream,
            transform: @escaping (Upstream.Output) -> Output?
        ) {
            self.upstream = upstream
            self.transform = transform
        }
    }
}

extension Publishers.CompactMap {
    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Input == Output, Downstream.Failure == Failure {
        upstream.subscribe(Inner(downstream: subscriber, filter: transform))
    }
}
