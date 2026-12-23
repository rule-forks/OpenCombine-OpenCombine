extension Publishers.TryFilter {

    public func filter(
        _ isIncluded: @escaping (Output) -> Bool
    ) -> Publishers.TryFilter<Upstream> {
        return .init(upstream: upstream) { try self.isIncluded($0) && isIncluded($0) }
    }

    public func tryFilter(
        _ isIncluded: @escaping (Output) throws -> Bool
    ) -> Publishers.TryFilter<Upstream> {
        return .init(upstream: upstream) { try self.isIncluded($0) && isIncluded($0) }
    }
}

extension Publishers {

    public struct TryFilter<Upstream>: Publisher where Upstream: Publisher {
        public let upstream: Upstream

        public let isIncluded: (Upstream.Output) throws -> Bool

        public init(
            upstream: Upstream,
            isIncluded: @escaping (Upstream.Output) throws -> Bool
        ) {
            self.upstream = upstream
            self.isIncluded = isIncluded
        }
    }
}

extension Publishers.TryFilter {
    public typealias Output = Upstream.Output

    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where
        Upstream.Output == Downstream.Input,
        Downstream.Failure == any Failure
    {
        upstream.subscribe(Inner(downstream: subscriber, filter: isIncluded))
    }
}
