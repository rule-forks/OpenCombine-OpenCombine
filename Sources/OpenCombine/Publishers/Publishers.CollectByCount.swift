#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func collect(_ count: Int) -> Publishers.CollectByCount<Self> {
        return .init(upstream: self, count: count)
    }
}

extension Publishers {

    public struct CollectByCount<Upstream: Publisher>: Publisher {

        public typealias Output = [Upstream.Output]

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let count: Int

        public init(upstream: Upstream, count: Int) {
            self.upstream = upstream
            self.count = count
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Failure == Failure, Downstream.Input == Output {
            upstream.subscribe(Inner(downstream: subscriber, count: count))
        }
    }
}

extension Publishers.CollectByCount: Equatable where Upstream: Equatable {}

extension Publishers.CollectByCount {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Downstream.Input == [Upstream.Output],
        Downstream.Failure == Upstream.Failure
    {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream

        private let count: Int

        private var buffer: [Input] = []

        private var subscription: any Subscription?

        private var finished = false

        private let lock = unsafe UnfairLock.allocate()

        init(downstream: Downstream, count: Int) {
            self.downstream = downstream
            self.count = count
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            if finished || self.subscription != nil {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            self.subscription = subscription
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receive(_ input: Upstream.Output) -> Subscribers.Demand {
            unsafe lock.lock()
            if subscription == nil {
                unsafe lock.unlock()
                return .none
            }
            buffer.append(input)
            guard buffer.count == count else {
                unsafe lock.unlock()
                return .none
            }
            let output = self.buffer.take()
            unsafe lock.unlock()
            return downstream.receive(output) * count
        }

        func receive(completion: Subscribers.Completion<Upstream.Failure>) {
            unsafe lock.lock()
            subscription = nil
            finished = true
            switch completion {
            case .finished:
                if buffer.isEmpty {
                    unsafe lock.unlock()
                } else {
                    let buffer = self.buffer.take()
                    unsafe lock.unlock()
                    _ = downstream.receive(buffer)
                }

            case .failure:
                buffer = []
                unsafe lock.unlock()
            }
            downstream.receive(completion: completion)
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            if let subscription = self.subscription {
                unsafe lock.unlock()
                subscription.request(demand * count)
            } else {
                unsafe lock.unlock()
            }
        }

        func cancel() {
            unsafe lock.lock()
            if let subscription = self.subscription.take() {
                buffer = []
                finished = true
                unsafe lock.unlock()
                subscription.cancel()
            } else {
                unsafe lock.unlock()
            }
        }

        var description: String { return "CollectByCount" }

        var customMirror: Mirror {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("upstreamSubscription", subscription as Any),
                ("buffer", buffer),
                ("count", count),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}
