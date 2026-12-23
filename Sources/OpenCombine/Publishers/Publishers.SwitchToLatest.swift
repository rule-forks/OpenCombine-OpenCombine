#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher where Output: Publisher, Output.Failure == Failure {

    public func switchToLatest() -> Publishers.SwitchToLatest<Output, Self> {
        return .init(upstream: self)
    }
}

extension Publisher where Output: Publisher, Failure == Never {

    public func switchToLatest()
        -> Publishers.SwitchToLatest<
            Output, Publishers.SetFailureType<Self, Output.Failure>
        >
    {
        return setFailureType(to: Output.Failure.self).switchToLatest()
    }
}

extension Publisher where Output: Publisher, Failure == Never, Output.Failure == Never {

    public func switchToLatest() -> Publishers.SwitchToLatest<Output, Self> {
        return .init(upstream: self)
    }
}

extension Publisher where Output: Publisher, Output.Failure == Never {

    public func switchToLatest()
        -> Publishers.SwitchToLatest<
            Publishers.SetFailureType<Output, Failure>,
            Publishers.Map<Self, Publishers.SetFailureType<Output, Failure>>
        >
    {
        return map { $0.setFailureType(to: Failure.self) }.switchToLatest()
    }
}

extension Publishers {

    public struct SwitchToLatest<NestedPublisher: Publisher, Upstream: Publisher>: Publisher
    where
        Upstream.Output == NestedPublisher,
        Upstream.Failure == NestedPublisher.Failure
    {
        public typealias Output = NestedPublisher.Output

        public typealias Failure = NestedPublisher.Failure

        public let upstream: Upstream

        public init(upstream: Upstream) {
            self.upstream = upstream
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Output, Downstream.Failure == Failure {
            let outer = Outer(downstream: subscriber)
            subscriber.receive(subscription: outer)
            upstream.subscribe(outer)
        }
    }
}

extension Publishers.SwitchToLatest {
    @safe
    fileprivate final class Outer<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Downstream.Input == NestedPublisher.Output,
        Downstream.Failure == Upstream.Failure
    {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream
        private var outerSubscription: any Subscription?
        private var currentInnerSubscription: any Subscription?
        private var currentInnerIndex: UInt64 = 0
        private var nextInnerIndex: UInt64 = 1
        private let lock = unsafe UnfairLock.allocate()
        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()
        private var cancelled = false
        private var finished = false
        private var sentCompletion = false
        private var awaitingInnerSubscription = false
        private var downstreamDemand = Subscribers.Demand.none

        init(downstream: Downstream) {
            self.downstream = downstream
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard outerSubscription == nil && !cancelled else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            outerSubscription = subscription
            unsafe lock.unlock()
            subscription.request(.unlimited)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            if cancelled || finished {
                unsafe lock.unlock()
                return .none
            }

            if let currentInnerSubscription = self.currentInnerSubscription.take() {
                unsafe lock.unlock()
                currentInnerSubscription.cancel()
                unsafe lock.lock()
            }

            let index = nextInnerIndex
            currentInnerIndex = index
            nextInnerIndex += 1
            awaitingInnerSubscription = true
            unsafe lock.unlock()
            input.subscribe(Side(inner: self, index: index))
            return .none
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            outerSubscription = nil
            finished = true

            if cancelled {
                unsafe lock.unlock()
                return
            }

            switch completion {
            case .finished:
                if awaitingInnerSubscription {
                    unsafe lock.unlock()
                    return
                }
                if currentInnerSubscription == nil {
                    sentCompletion = true
                    unsafe lock.unlock()
                    unsafe downstreamLock.lock()
                    downstream.receive(completion: completion)
                    unsafe downstreamLock.unlock()
                } else {
                    unsafe lock.unlock()
                }

            case .failure:
                let currentInnerSubscription = self.currentInnerSubscription.take()
                sentCompletion = true
                unsafe lock.unlock()
                currentInnerSubscription?.cancel()
                unsafe downstreamLock.lock()
                downstream.receive(completion: completion)
                unsafe downstreamLock.unlock()
            }
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            downstreamDemand += demand
            if let currentInnerSubscription = self.currentInnerSubscription {
                unsafe lock.unlock()
                currentInnerSubscription.request(demand)
            } else {
                unsafe lock.unlock()
            }
        }

        func cancel() {
            unsafe lock.lock()
            cancelled = true
            let currentInnerSubscription = self.currentInnerSubscription.take()
            let outerSubscription = self.outerSubscription.take()
            unsafe lock.unlock()

            currentInnerSubscription?.cancel()
            outerSubscription?.cancel()
        }

        var description: String { return "SwitchToLatest" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }

        private func receiveInner(subscription: some Subscription, _ index: UInt64) {
            unsafe lock.lock()
            guard currentInnerIndex == index && !cancelled && currentInnerSubscription == nil else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }

            currentInnerSubscription = subscription
            awaitingInnerSubscription = false
            let downstreamDemand = self.downstreamDemand
            unsafe lock.unlock()
            if downstreamDemand > 0 {
                subscription.request(downstreamDemand)
            }
        }

        private func receiveInner(
            _ input: NestedPublisher.Output,
            _ index: UInt64
        ) -> Subscribers.Demand {
            unsafe lock.lock()
            guard currentInnerIndex == index && !cancelled else {
                unsafe lock.unlock()
                return .none
            }

            downstreamDemand -= 1

            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            let newDemand = downstream.receive(input)
            unsafe downstreamLock.unlock()
            if newDemand > 0 {
                unsafe lock.lock()
                downstreamDemand += newDemand
                unsafe lock.unlock()
            }

            return newDemand
        }

        private func receiveInner(
            completion: Subscribers.Completion<Failure>,
            _ index: UInt64
        ) {
            unsafe lock.lock()
            guard currentInnerIndex == index && !cancelled else {
                unsafe lock.unlock()
                return
            }
            precondition(!awaitingInnerSubscription, "Unexpected completion")
            currentInnerSubscription = nil
            switch completion {
            case .finished:
                if sentCompletion || !finished {
                    unsafe lock.unlock()
                    return
                }
                sentCompletion = true
                unsafe lock.unlock()
                unsafe downstreamLock.lock()
                downstream.receive(completion: completion)
                unsafe downstreamLock.unlock()

            case .failure:
                if sentCompletion {
                    unsafe lock.unlock()
                    return
                }
                cancelled = true
                let outerSubscription = self.outerSubscription.take()
                sentCompletion = true
                unsafe lock.unlock()
                outerSubscription?.cancel()
                unsafe downstreamLock.lock()
                downstream.receive(completion: completion)
                unsafe downstreamLock.unlock()
            }
        }
    }
}

extension Publishers.SwitchToLatest.Outer {
    private struct Side: Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    {
        typealias Input = NestedPublisher.Output

        typealias Failure = NestedPublisher.Failure

        typealias Outer =
            Publishers.SwitchToLatest<NestedPublisher, Upstream>.Outer<Downstream>

        private let index: UInt64
        private let outer: Outer

        let combineIdentifier = CombineIdentifier()

        init(inner: Outer, index: UInt64) {
            self.index = index
            self.outer = inner
        }

        func receive(subscription: any Subscription) {
            outer.receiveInner(subscription: subscription, index)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            return outer.receiveInner(input, index)
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            outer.receiveInner(completion: completion, index)
        }

        var description: String { return "SwitchToLatest" }

        var customMirror: Mirror {
            let children = CollectionOfOne<Mirror.Child>(
                ("parentSubscription", outer.combineIdentifier)
            )
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}
