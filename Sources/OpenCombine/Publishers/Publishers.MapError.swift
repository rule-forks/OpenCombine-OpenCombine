extension Publishers {

    public struct MapError<Upstream: Publisher, Failure: Swift.Error>: Publisher {
        public let upstream: Upstream

        public let transform: (Upstream.Failure) -> Failure

        public init(upstream: Upstream, _ map: @escaping (Upstream.Failure) -> Failure) {
            self.upstream = upstream
            self.transform = map
        }
    }
}

extension Publishers.MapError {
    public typealias Output = Upstream.Output

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where
        Failure == Downstream.Failure,
        Upstream.Output == Downstream.Input
    {
        upstream.subscribe(Inner(downstream: subscriber, map: transform))
    }
}

extension Publisher {

    public func mapError<NewFailure: Swift.Error>(
        _ transform: @escaping (Failure) -> NewFailure
    ) -> Publishers.MapError<Self, NewFailure> {
        return Publishers.MapError(upstream: self, transform)
    }
}
