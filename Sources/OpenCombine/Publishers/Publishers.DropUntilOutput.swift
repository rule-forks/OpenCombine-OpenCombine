#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func drop<Other: Publisher>(
        untilOutputFrom publisher: Other
    ) -> Publishers.DropUntilOutput<Self, Other> where Failure == Other.Failure {
        return .init(upstream: self, other: publisher)
    }
}

extension Publishers {

    public struct DropUntilOutput<Upstream: Publisher, Other: Publisher>: Publisher
    where Upstream.Failure == Other.Failure {
        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let other: Other

        public init(upstream: Upstream, other: Other) {
            self.upstream = upstream
            self.other = other
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Output == Downstream.Input,
            Other.Failure == Downstream.Failure
        {
            let inner = Inner(downstream: subscriber)
            subscriber.receive(subscription: inner)
            other.subscribe(Inner.OtherSubscriber(inner: inner))
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.DropUntilOutput: Equatable
where Upstream: Equatable, Other: Equatable {}

extension Publishers.DropUntilOutput {
    @safe
    fileprivate final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream

        private var triggered = false

        private let lock = unsafe UnfairLock.allocate()

        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        private var upstreamSubscription: any Subscription?

        private var pendingDemand = Subscribers.Demand.none

        private var otherSubscription: any Subscription?

        private var otherFinished = false

        private var cancelled = false

        init(downstream: Downstream) {
            self.downstream = downstream
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard upstreamSubscription == nil && !cancelled else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            upstreamSubscription = subscription
            if pendingDemand > 0 {
                unsafe lock.unlock()
                subscription.request(pendingDemand)
            } else {
                unsafe lock.unlock()
            }
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            if !triggered || cancelled {
                pendingDemand -= 1
                unsafe lock.unlock()
                return .none
            }
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            let newDemand = downstream.receive(input)
            unsafe downstreamLock.unlock()
            return newDemand
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            if cancelled {
                unsafe lock.unlock()
                return
            }
            cancelled = true
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            downstream.receive(completion: completion)
            unsafe downstreamLock.unlock()
        }

        private func receiveOther(subscription: some Subscription) {
            guard otherSubscription == nil else {
                subscription.cancel()
                return
            }
            otherSubscription = subscription
            subscription.request(.max(1))
        }

        private func receiveOther(_ input: Other.Output) -> Subscribers.Demand {
            unsafe lock.lock()
            triggered = true
            otherSubscription = nil
            unsafe lock.unlock()
            return .none
        }

        private func receiveOther(completion: Subscribers.Completion<Other.Failure>) {
            unsafe lock.lock()
            if triggered {
                otherSubscription = nil
                unsafe lock.unlock()
                return
            }

            otherFinished = true
            if let upstreamSubscription = self.upstreamSubscription.take() {
                unsafe lock.unlock()
                upstreamSubscription.cancel()
            } else {
                unsafe lock.unlock()
            }
            unsafe downstreamLock.lock()
            downstream.receive(completion: completion)
            unsafe downstreamLock.unlock()
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            pendingDemand += demand
            if let subscription = upstreamSubscription {
                unsafe lock.unlock()
                subscription.request(demand)
            } else {
                unsafe lock.unlock()
            }
        }

        func cancel() {
            unsafe lock.lock()
            let upstreamSubscription = self.upstreamSubscription.take()
            let otherSubscription = self.otherSubscription.take()
            cancelled = true
            unsafe lock.unlock()

            upstreamSubscription?.cancel()
            otherSubscription?.cancel()
        }

        var description: String { return "DropUntilOutput" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }
    }
}

extension Publishers.DropUntilOutput.Inner {
    fileprivate struct OtherSubscriber: Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    {
        let inner: Publishers.DropUntilOutput<Upstream, Other>.Inner<Downstream>

        var combineIdentifier: CombineIdentifier {
            return inner.combineIdentifier
        }

        func receive(subscription: any Subscription) {
            inner.receiveOther(subscription: subscription)
        }

        func receive(_ input: Other.Output) -> Subscribers.Demand {
            return inner.receiveOther(input)
        }

        func receive(completion: Subscribers.Completion<Other.Failure>) {
            inner.receiveOther(completion: completion)
        }

        var description: String { return "DropUntilOutput" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }
    }
}
