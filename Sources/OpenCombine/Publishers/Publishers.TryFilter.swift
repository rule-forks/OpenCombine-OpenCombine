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

        public typealias Output = Upstream.Output

        public typealias Failure = Swift.Error

        public let upstream: Upstream

        public let isIncluded: (Upstream.Output) throws -> Bool

        public init(
            upstream: Upstream,
            isIncluded: @escaping (Upstream.Output) throws -> Bool
        ) {
            self.upstream = upstream
            self.isIncluded = isIncluded
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Output == Downstream.Input,
            Downstream.Failure == any Failure
        {
            upstream.subscribe(Inner(downstream: subscriber, filter: isIncluded))
        }
    }
}

extension Publishers.TryFilter {
    private final class Inner<Downstream: Subscriber>: FilterProducer<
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
