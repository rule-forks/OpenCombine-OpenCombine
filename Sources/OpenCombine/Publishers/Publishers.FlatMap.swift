#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func flatMap<Result, Child: Publisher>(
        maxPublishers: Subscribers.Demand = .unlimited,
        _ transform: @escaping (Output) -> Child
    ) -> Publishers.FlatMap<Child, Self>
    where Result == Child.Output, Failure == Child.Failure {
        return .init(
            upstream: self,
            maxPublishers: maxPublishers,
            transform: transform
        )
    }
}

extension Publisher where Failure == Never {

    public func flatMap<Child: Publisher>(
        maxPublishers: Subscribers.Demand = .unlimited,
        _ transform: @escaping (Output) -> Child
    ) -> Publishers.FlatMap<Child, Publishers.SetFailureType<Self, Child.Failure>> {
        return setFailureType(to: Child.Failure.self)
            .flatMap(maxPublishers: maxPublishers, transform)
    }

    public func flatMap<Child: Publisher>(
        maxPublishers: Subscribers.Demand = .unlimited,
        _ transform: @escaping (Output) -> Child
    ) -> Publishers.FlatMap<Child, Self> where Child.Failure == Never {
        return .init(upstream: self, maxPublishers: maxPublishers, transform: transform)
    }
}

extension Publisher {

    public func flatMap<Child: Publisher>(
        maxPublishers: Subscribers.Demand = .unlimited,
        _ transform: @escaping (Output) -> Child
    ) -> Publishers.FlatMap<Publishers.SetFailureType<Child, Failure>, Self>
    where Child.Failure == Never {
        return flatMap(maxPublishers: maxPublishers) {
            transform($0).setFailureType(to: Failure.self)
        }
    }
}

extension Publishers {

    public struct FlatMap<Child: Publisher, Upstream: Publisher>: Publisher
    where Child.Failure == Upstream.Failure {
        public typealias Output = Child.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let maxPublishers: Subscribers.Demand

        public let transform: (Upstream.Output) -> Child

        public init(
            upstream: Upstream,
            maxPublishers: Subscribers.Demand,
            transform: @escaping (Upstream.Output) -> Child
        ) {
            self.upstream = upstream
            self.maxPublishers = maxPublishers
            self.transform = transform
        }
        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Child.Output == Downstream.Input, Upstream.Failure == Downstream.Failure {
            let outer = Outer(
                downstream: subscriber,
                maxPublishers: maxPublishers,
                map: transform
            )
            subscriber.receive(subscription: outer)
            upstream.subscribe(outer)
        }
    }
}

extension Publishers.FlatMap {
    @safe
    private final class Outer<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Child.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output
        typealias Failure = Upstream.Failure

        private typealias SubscriptionIndex = Int

        private var outerSubscription: any Subscription?

        private let outerLock = unsafe UnfairRecursiveLock.allocate()

        private let lock = unsafe UnfairLock.allocate()

        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        private let downstream: Downstream

        private var downstreamDemand = Subscribers.Demand.none

        private var downstreamRecursive = false

        private var innerRecursive = false
        private var subscriptions = [SubscriptionIndex: any Subscription]()
        private var nextInnerIndex: SubscriptionIndex = 0
        private var pendingSubscriptions = 0
        private var buffer = [(SubscriptionIndex, Child.Output)]()
        private let maxPublishers: Subscribers.Demand
        private let map: (Input) -> Child
        private var cancelledOrCompleted = false
        private var outerFinished = false

        init(
            downstream: Downstream,
            maxPublishers: Subscribers.Demand,
            map: @escaping (Upstream.Output) -> Child
        ) {
            self.downstream = downstream
            self.maxPublishers = maxPublishers
            self.map = map
        }

        deinit {
            unsafe outerLock.deallocate()
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        fileprivate func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard outerSubscription == nil, !cancelledOrCompleted else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            outerSubscription = subscription
            unsafe lock.unlock()
            subscription.request(maxPublishers)
        }

        fileprivate func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            let cancelledOrCompleted = self.cancelledOrCompleted
            unsafe lock.unlock()
            if cancelledOrCompleted {
                return .none
            }
            let child = map(input)
            unsafe lock.lock()
            let innerIndex = nextInnerIndex
            nextInnerIndex += 1
            pendingSubscriptions += 1
            unsafe lock.unlock()
            child.subscribe(Side(index: innerIndex, inner: self))
            return .none
        }

        fileprivate func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            outerSubscription = nil
            outerFinished = true
            switch completion {
            case .finished:
                releaseLockThenSendCompletionDownstreamIfNeeded(outerFinished: true)
                return

            case .failure:
                let wasAlreadyCancelledOrCompleted = cancelledOrCompleted
                cancelledOrCompleted = true
                for (_, subscription) in subscriptions {
                    subscription.cancel()
                }
                subscriptions = [:]
                unsafe lock.unlock()
                if wasAlreadyCancelledOrCompleted {
                    return
                }
                unsafe downstreamLock.lock()
                downstream.receive(completion: completion)
                unsafe downstreamLock.unlock()
            }
        }

        fileprivate func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            if downstreamRecursive {
                downstreamDemand += demand
                return
            }
            unsafe lock.lock()
            if cancelledOrCompleted {
                unsafe lock.unlock()
                return
            }
            if demand == .unlimited {
                downstreamDemand = .unlimited
                let buffer = self.buffer.take()
                let subscriptions = self.subscriptions
                unsafe lock.unlock()
                unsafe downstreamLock.lock()
                downstreamRecursive = true
                for (_, childOutput) in buffer {
                    _ = downstream.receive(childOutput)
                }
                downstreamRecursive = false
                unsafe downstreamLock.unlock()
                for (_, subscription) in subscriptions {
                    subscription.request(.unlimited)
                }
                unsafe lock.lock()
            } else {
                downstreamDemand += demand
                while !buffer.isEmpty && downstreamDemand > 0 {
                    let (index, value) = buffer.removeFirst()
                    downstreamDemand -= 1
                    let subscription = subscriptions[index]
                    unsafe lock.unlock()
                    unsafe downstreamLock.lock()
                    downstreamRecursive = true
                    let additionalDemand = downstream.receive(value)
                    downstreamRecursive = false
                    unsafe downstreamLock.unlock()
                    if additionalDemand != .none {
                        unsafe lock.lock()
                        downstreamDemand += additionalDemand
                        unsafe lock.unlock()
                    }
                    if let subscription {
                        innerRecursive = true
                        subscription.request(.max(1))
                        innerRecursive = false
                    }
                    unsafe lock.lock()
                }
            }
            releaseLockThenSendCompletionDownstreamIfNeeded(outerFinished: outerFinished)
        }

        fileprivate func cancel() {
            unsafe lock.lock()
            if cancelledOrCompleted {
                unsafe lock.unlock()
                return
            }
            cancelledOrCompleted = true
            let subscriptions = self.subscriptions.take()
            let outerSubscription = self.outerSubscription.take()
            unsafe lock.unlock()
            for (_, subscription) in subscriptions {
                subscription.cancel()
            }
            outerSubscription?.cancel()
        }

        fileprivate var description: String { return "FlatMap" }

        fileprivate var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        fileprivate var playgroundDescription: Any { return description }

        private func receiveInner(
            subscription: some Subscription,
            _ index: SubscriptionIndex
        ) {
            unsafe lock.lock()
            pendingSubscriptions -= 1
            subscriptions[index] = subscription

            let demand =
                downstreamDemand == .unlimited
                ? Subscribers.Demand.unlimited
                : .max(1)

            unsafe lock.unlock()
            subscription.request(demand)
        }

        private func receiveInner(
            _ input: Child.Output,
            _ index: SubscriptionIndex
        ) -> Subscribers.Demand {
            unsafe lock.lock()
            if downstreamDemand == .unlimited {
                unsafe lock.unlock()
                unsafe downstreamLock.lock()
                downstreamRecursive = true
                _ = downstream.receive(input)
                downstreamRecursive = false
                unsafe downstreamLock.unlock()
                return .none
            }
            if downstreamDemand == .none || innerRecursive {
                buffer.append((index, input))
                unsafe lock.unlock()
                return .none
            }
            downstreamDemand -= 1
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            downstreamRecursive = true
            let newDemand = downstream.receive(input)
            downstreamRecursive = false
            unsafe downstreamLock.unlock()
            if newDemand > 0 {
                unsafe lock.lock()
                downstreamDemand += newDemand
                unsafe lock.unlock()
            }
            return .max(1)
        }

        private func receiveInner(
            completion: Subscribers.Completion<Child.Failure>,
            _ index: SubscriptionIndex
        ) {
            switch completion {
            case .finished:
                unsafe lock.lock()
                subscriptions.removeValue(forKey: index)
                let downstreamCompleted = releaseLockThenSendCompletionDownstreamIfNeeded(
                    outerFinished: outerFinished
                )
                if !downstreamCompleted {
                    requestOneMorePublisher()
                }

            case .failure:
                unsafe lock.lock()
                if cancelledOrCompleted {
                    unsafe lock.unlock()
                    return
                }
                cancelledOrCompleted = true
                let subscriptions = self.subscriptions.take()
                unsafe lock.unlock()
                for (i, subscription) in subscriptions where i != index {
                    subscription.cancel()
                }
                unsafe downstreamLock.lock()
                downstream.receive(completion: completion)
                unsafe downstreamLock.unlock()
            }
        }

        private func requestOneMorePublisher() {
            if maxPublishers != .unlimited {
                unsafe outerLock.lock()
                outerSubscription?.request(.max(1))
                unsafe outerLock.unlock()
            }
        }

        @discardableResult
        private func releaseLockThenSendCompletionDownstreamIfNeeded(
            outerFinished: Bool
        ) -> Bool {
            #if DEBUG
                unsafe lock.assertOwner()
            #endif
            if !cancelledOrCompleted && outerFinished && buffer.isEmpty && subscriptions.count + pendingSubscriptions == 0 {
                cancelledOrCompleted = true
                unsafe lock.unlock()
                unsafe downstreamLock.lock()
                downstream.receive(completion: .finished)
                unsafe downstreamLock.unlock()
                return true
            }

            unsafe lock.unlock()
            return false
        }

        private struct Side: Subscriber,
            CustomStringConvertible,
            CustomReflectable,
            CustomPlaygroundDisplayConvertible
        {
            private let index: SubscriptionIndex
            private let inner: Outer
            fileprivate let combineIdentifier = CombineIdentifier()

            fileprivate init(index: SubscriptionIndex, inner: Outer) {
                self.index = index
                self.inner = inner
            }

            fileprivate func receive(subscription: any Subscription) {
                inner.receiveInner(subscription: subscription, index)
            }

            fileprivate func receive(_ input: Child.Output) -> Subscribers.Demand {
                return inner.receiveInner(input, index)
            }

            fileprivate func receive(completion: Subscribers.Completion<Child.Failure>) {
                inner.receiveInner(completion: completion, index)
            }

            fileprivate var description: String { return "FlatMap" }

            fileprivate var customMirror: Mirror {
                let children = CollectionOfOne<Mirror.Child>(
                    ("parentSubscription", inner.combineIdentifier)
                )
                return Mirror(self, children: children)
            }

            fileprivate var playgroundDescription: Any { return description }
        }
    }
}
