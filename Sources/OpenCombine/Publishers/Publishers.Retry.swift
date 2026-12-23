#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func retry(_ retries: Int) -> Publishers.Retry<Self> {
        return .init(upstream: self, retries: retries)
    }
}

extension Publishers {

    public struct Retry<Upstream: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let retries: Int?

        public init(upstream: Upstream, retries: Int?) {
            self.upstream = upstream
            self.retries = retries
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Output, Downstream.Failure == Failure {
            upstream.subscribe(Inner(parent: self, downstream: subscriber))
        }
    }
}

extension Publishers.Retry: Equatable where Upstream: Equatable {}

extension Publishers.Retry {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Failure == Failure, Downstream.Input == Output {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private enum State {
            case ready(Publishers.Retry<Upstream>, Downstream)
            case terminal
        }

        private enum Chances {
            case finite(Int)
            case infinite
        }

        private let lock = unsafe UnfairLock.allocate()

        private var state: State

        private var upstreamSubscription: any Subscription?

        private var remaining: Chances

        private var downstreamNeedsSubscription = true

        private var downstreamDemand = Subscribers.Demand.none

        private var completionRecursion = false

        private var needsSubscribe = false

        init(parent: Publishers.Retry<Upstream>, downstream: Downstream) {
            state = .ready(parent, downstream)
            remaining = parent.retries.map(Chances.finite) ?? .infinite
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .ready(_, let downstream) = state, upstreamSubscription == nil
            else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            upstreamSubscription = subscription
            let downstreamDemand = self.downstreamDemand
            let downstreamNeedsSubscription = self.downstreamNeedsSubscription
            self.downstreamNeedsSubscription = false
            unsafe lock.unlock()
            if downstreamNeedsSubscription {
                downstream.receive(subscription: self)
            }
            if downstreamDemand != .none {
                subscription.request(downstreamDemand)
            }
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .ready(_, let downstream) = state else {
                unsafe lock.unlock()
                return .none
            }
            downstreamDemand -= 1
            unsafe lock.unlock()

            let newDemand = downstream.receive(input)

            if newDemand == .none { return .none }

            unsafe lock.lock()
            downstreamDemand += newDemand

            if let upstreamSubscription = self.upstreamSubscription {
                unsafe lock.unlock()
                upstreamSubscription.request(newDemand)
            } else {
                unsafe lock.unlock()
            }

            return .none
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .ready(let parent, let downstream) = state else {
                unsafe lock.unlock()
                return
            }

            if case .failure = completion {
                upstreamSubscription = nil
                switch remaining {
                case .finite(0):
                    break

                case .finite(let attempts):
                    remaining = .finite(attempts - 1)
                    fallthrough

                case .infinite:
                    if completionRecursion {
                        needsSubscribe = true
                        unsafe lock.unlock()
                        return
                    }
                    repeat {
                        completionRecursion = true
                        needsSubscribe = false
                        unsafe lock.unlock()
                        parent.upstream.subscribe(self)
                        unsafe lock.lock()
                        completionRecursion = false
                    } while needsSubscribe
                    unsafe lock.unlock()
                    return
                }
            }

            state = .terminal
            unsafe lock.unlock()
            downstream.receive(completion: completion)
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            guard case .ready = state else {
                unsafe lock.unlock()
                return
            }
            downstreamDemand += demand
            if let upstreamSubscription = self.upstreamSubscription {
                unsafe lock.unlock()
                upstreamSubscription.request(demand)
            } else {
                unsafe lock.unlock()
            }
        }

        func cancel() {
            unsafe lock.lock()
            guard case .ready = state else {
                unsafe lock.unlock()
                return
            }
            state = .terminal
            if let upstreamSubscription = self.upstreamSubscription {
                unsafe lock.unlock()
                upstreamSubscription.cancel()
            } else {
                unsafe lock.unlock()
            }
        }

        var description: String { return "Retry" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }
    }
}
