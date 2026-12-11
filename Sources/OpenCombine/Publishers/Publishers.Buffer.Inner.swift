#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

extension Publisher {

    public func buffer(
        size: Int,
        prefetch: Publishers.PrefetchStrategy,
        whenFull: Publishers.BufferingStrategy<Failure>
    ) -> Publishers.Buffer<Self> {
        return .init(
            upstream: self,
            size: size,
            prefetch: prefetch,
            whenFull: whenFull
        )
    }
}

extension Publishers {

    public enum PrefetchStrategy {

        case keepFull

        case byRequest
    }

    public enum BufferingStrategy<Failure: Swift.Error> {

        case dropNewest

        case dropOldest

        case customError(() -> Failure)
    }

    public struct Buffer<Upstream: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let size: Int

        public let prefetch: Publishers.PrefetchStrategy

        public let whenFull: Publishers.BufferingStrategy<Failure>

        public init(
            upstream: Upstream,
            size: Int,
            prefetch: Publishers.PrefetchStrategy,
            whenFull: Publishers.BufferingStrategy<Failure>
        ) {
            self.upstream = upstream
            self.size = size
            self.prefetch = prefetch
            self.whenFull = whenFull
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Output, Downstream.Failure == Failure {
            let inner = Inner(
                downstream: subscriber,
                size: size,
                prefetch: prefetch,
                whenFull: whenFull
            )
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.PrefetchStrategy: Equatable {}

extension Publishers.PrefetchStrategy: Hashable {}

extension Publishers.Buffer {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let lock = unsafe UnfairLock.allocate()

        private var recursion = false

        private let size: Int

        private let prefetch: Publishers.PrefetchStrategy

        private let whenFull: Publishers.BufferingStrategy<Failure>

        private let downstream: Downstream

        private var state = SubscriptionStatus.awaitingSubscription

        private var downstreamDemand = Subscribers.Demand.none

        private var values = [Input]()

        private var upstreamFailed = false

        private var terminal: Subscribers.Completion<Failure>?

        init(
            downstream: Downstream,
            size: Int,
            prefetch: Publishers.PrefetchStrategy,
            whenFull: Publishers.BufferingStrategy<Failure>
        ) {
            self.size = size
            self.prefetch = prefetch
            self.whenFull = whenFull
            self.downstream = downstream
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .subscribed(subscription)
            unsafe lock.unlock()

            let upstreamDemand: Subscribers.Demand
            switch prefetch {
            case .keepFull:
                upstreamDemand = .max(size)

            case .byRequest:
                upstreamDemand = .unlimited
            }
            subscription.request(upstreamDemand)
            downstream.receive(subscription: self)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = state else {
                unsafe lock.unlock()
                return .none
            }
            switch terminal {
            case nil, .finished?:
                if values.count >= size {
                    switch whenFull {
                    case .dropNewest:
                        unsafe lock.unlock()
                        return drain()

                    case .dropOldest:
                        values.removeFirst()

                    case .customError(let makeError):
                        terminal = .failure(makeError())
                        unsafe lock.unlock()
                        subscription.cancel()
                        return .none
                    }
                }

                values.append(input)
                unsafe lock.unlock()
                return drain()

            case .failure?:
                unsafe lock.unlock()
                return .none
            }
        }

        func receive(completion: Subscribers.Completion<Upstream.Failure>) {
            unsafe lock.lock()
            guard case .subscribed = state, terminal == nil else {
                unsafe lock.unlock()
                return
            }
            terminal = completion
            unsafe lock.unlock()
            _ = drain()
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = state else {
                unsafe lock.unlock()
                return
            }
            downstreamDemand += demand
            let recursion = self.recursion
            unsafe lock.unlock()
            if recursion {
                return
            }

            let more = drain()
            if more != .none {
                subscription.request(more)
            }
        }

        func cancel() {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = state else {
                unsafe lock.unlock()
                return
            }
            state = .terminal
            values = []
            unsafe lock.unlock()
            subscription.cancel()
        }

        private func drain() -> Subscribers.Demand {
            var upstreamDemand = Subscribers.Demand.none
            unsafe lock.lock()
            while true {
                guard case .subscribed = state else {
                    unsafe lock.unlock()
                    return upstreamDemand
                }

                guard downstreamDemand > 0 else {
                    if let completion = terminal, case .failure = completion {
                        state = .terminal
                        unsafe lock.unlock()
                        downstream.receive(completion: completion)
                    } else {
                        unsafe lock.unlock()
                    }
                    return upstreamDemand
                }
                if values.isEmpty {
                    if let completion = terminal {
                        state = .terminal
                        unsafe lock.unlock()
                        downstream.receive(completion: completion)
                    } else {
                        unsafe lock.unlock()
                    }
                    return upstreamDemand
                }

                let poppedValues = lockedPop(downstreamDemand)
                assert(
                    poppedValues.count > 0,
                    """
                    We check that the buffer is not empty and downstreamDemand is \
                    nonzero, how can this be triggered?
                    """
                )

                downstreamDemand -= poppedValues.count

                recursion = true
                unsafe lock.unlock()

                var newDownstreamDemand = Subscribers.Demand.none
                var additionalUpstreamDemand = 0

                for value in poppedValues {
                    newDownstreamDemand += downstream.receive(value)
                    additionalUpstreamDemand += 1
                }

                if prefetch == .keepFull {
                    upstreamDemand += additionalUpstreamDemand
                }

                unsafe lock.lock()
                recursion = false
                downstreamDemand += newDownstreamDemand
            }
        }

        private func lockedPop(_ demand: Subscribers.Demand) -> [Input] {
            assert(demand > 0)
            guard let max = demand.max else {
                return values.take()
            }

            let poppedValues = Array(values.prefix(max))
            values.removeFirst(poppedValues.count)
            return poppedValues
        }

        var description: String { return "Buffer" }

        var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("values", values),
                ("state", state),
                ("downstreamDemand", downstreamDemand),
                ("terminal", terminal as Any),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}
