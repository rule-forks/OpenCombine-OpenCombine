#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {
    public func dropFirst(_ count: Int = 1) -> Publishers.Drop<Self> {
        return .init(upstream: self, count: count)
    }
}

extension Publishers {
    public struct Drop<Upstream: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let count: Int

        public init(upstream: Upstream, count: Int) {
            self.upstream = upstream
            self.count = count
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Failure == Downstream.Failure,
            Upstream.Output == Downstream.Input
        {
            let inner = Inner(downstream: subscriber, count: count)
            subscriber.receive(subscription: inner)
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.Drop: Equatable where Upstream: Equatable {}

extension Publishers.Drop {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscription,
        Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Upstream.Output == Downstream.Input,
        Upstream.Failure == Downstream.Failure
    {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream

        private let lock = unsafe UnfairLock.allocate()

        private var subscription: any Subscription?

        private var pendingDemand = Subscribers.Demand.none

        private var count: Int

        fileprivate init(downstream: Downstream, count: Int) {
            self.downstream = downstream
            self.count = count
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard self.subscription == nil else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            self.subscription = subscription
            precondition(count >= 0, "count must not be negative")
            let demandToRequestFromUpstream = pendingDemand + count
            unsafe lock.unlock()
            if demandToRequestFromUpstream != .none {
                subscription.request(demandToRequestFromUpstream)
            }
        }

        func receive(_ input: Upstream.Output) -> Subscribers.Demand {
            if count > 0 {
                count -= 1
                return .none
            }
            return downstream.receive(input)
        }

        func receive(completion: Subscribers.Completion<Upstream.Failure>) {
            unsafe lock.lock()
            subscription = nil
            unsafe lock.unlock()
            downstream.receive(completion: completion)
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            guard let subscription = self.subscription else {
                self.pendingDemand += demand
                unsafe lock.unlock()
                return
            }
            unsafe lock.unlock()
            subscription.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            let subscription = self.subscription.take()
            unsafe lock.unlock()
            subscription?.cancel()
        }

        var description: String { return "Drop" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }
    }
}
