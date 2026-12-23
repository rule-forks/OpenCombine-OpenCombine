#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func replaceEmpty(with output: Output) -> Publishers.ReplaceEmpty<Self> {
        return .init(upstream: self, output: output)
    }
}

extension Publishers {

    public struct ReplaceEmpty<Upstream: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let output: Upstream.Output

        public let upstream: Upstream

        public init(upstream: Upstream, output: Output) {
            self.upstream = upstream
            self.output = output
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Failure == Downstream.Failure,
            Upstream.Output == Downstream.Input
        {
            let inner = Inner(downstream: subscriber, output: output)
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.ReplaceEmpty: Equatable
where Upstream: Equatable, Upstream.Output: Equatable {}

extension Publishers.ReplaceEmpty {

    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Upstream.Failure == Downstream.Failure,
        Upstream.Output == Downstream.Input
    {

        typealias Input = Upstream.Output
        typealias Failure = Upstream.Failure

        private let output: Output
        private let downstream: Downstream

        private var receivedUpstream = false
        private var lock = unsafe UnfairLock.allocate()
        private var downstreamRequested = false
        private var finishedWithoutUpstream = false

        private var status = SubscriptionStatus.awaitingSubscription

        fileprivate init(downstream: Downstream, output: Output) {
            self.downstream = downstream
            self.output = output
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = status else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            status = .subscribed(subscription)
            unsafe lock.unlock()
            downstream.receive(subscription: self)
            subscription.request(.unlimited)
        }

        func receive(_ input: Upstream.Output) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = status else {
                unsafe lock.unlock()
                return .none
            }
            receivedUpstream = true
            unsafe lock.unlock()
            return downstream.receive(input)
        }

        func receive(completion: Subscribers.Completion<Upstream.Failure>) {
            unsafe lock.lock()
            guard case .subscribed = status else {
                unsafe lock.unlock()
                return
            }
            status = .terminal
            if receivedUpstream {
                unsafe lock.unlock()
                downstream.receive(completion: completion)
                return
            }
            switch completion {
            case .finished:
                if downstreamRequested {
                    unsafe lock.unlock()
                    _ = downstream.receive(output)
                    downstream.receive(completion: completion)
                    return
                }
                finishedWithoutUpstream = true
                unsafe lock.unlock()

            case .failure:
                unsafe lock.unlock()
                downstream.receive(completion: completion)
            }
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            downstreamRequested = true
            if finishedWithoutUpstream {
                unsafe lock.unlock()
                _ = downstream.receive(output)
                downstream.receive(completion: .finished)
                return
            }
            guard case .subscribed(let subscription) = status else {
                unsafe lock.unlock()
                return
            }
            unsafe lock.unlock()
            subscription.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = status else {
                unsafe lock.unlock()
                return
            }
            status = .terminal
            unsafe lock.unlock()
            subscription.cancel()
        }

        var description: String { return "ReplaceEmpty" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }
    }
}
