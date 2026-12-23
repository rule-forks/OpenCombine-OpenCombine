#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func prefix<Other: Publisher>(
        untilOutputFrom publisher: Other
    ) -> Publishers.PrefixUntilOutput<Self, Other> {
        return .init(upstream: self, other: publisher)
    }
}

extension Publishers {
    public struct PrefixUntilOutput<Upstream: Publisher, Other: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let other: Other

        public init(upstream: Upstream, other: Other) {
            self.upstream = upstream
            self.other = other
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Failure == Failure, Downstream.Input == Output {
            upstream.subscribe(Inner(downstream: subscriber, trigger: other))
        }
    }
}

extension Publishers.PrefixUntilOutput {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private struct Termination: Subscriber {

            let inner: Inner

            var combineIdentifier: CombineIdentifier {
                return inner.combineIdentifier
            }

            func receive(subscription: any Subscription) {
                inner.terminationReceive(subscription: subscription)
            }

            func receive(_ input: Other.Output) -> Subscribers.Demand {
                return inner.terminationReceive(input)
            }

            func receive(completion: Subscribers.Completion<Other.Failure>) {
                inner.terminationReceive(completion: completion)
            }
        }

        private var termination: Termination?
        private var prefixState = SubscriptionStatus.awaitingSubscription
        private var terminationState = SubscriptionStatus.awaitingSubscription
        private var triggered = false
        private let lock = unsafe UnfairLock.allocate()
        private let downstream: Downstream

        init(downstream: Downstream, trigger: Other) {
            self.downstream = downstream
            let termination = Termination(inner: self)
            self.termination = termination
            trigger.subscribe(termination)
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = prefixState else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            prefixState = triggered ? .terminal : .subscribed(subscription)
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = prefixState else {
                unsafe lock.unlock()
                return .none
            }
            unsafe lock.unlock()
            return downstream.receive(input)
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            let prefixState = self.prefixState
            let terminationSubscription = terminationState.subscription
            self.prefixState = .terminal
            terminationState = .terminal
            termination = nil
            unsafe lock.unlock()
            terminationSubscription?.cancel()
            if case .subscribed = prefixState {
                downstream.receive(completion: completion)
            }
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = prefixState else {
                unsafe lock.unlock()
                return
            }
            unsafe lock.unlock()
            subscription.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            let prefixSubscription = prefixState.subscription
            let terminationSubscription = terminationState.subscription
            prefixState = .terminal
            terminationState = .terminal
            unsafe lock.unlock()
            prefixSubscription?.cancel()
            terminationSubscription?.cancel()
        }

        private func terminationReceive(subscription: some Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = terminationState else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            terminationState = .subscribed(subscription)
            unsafe lock.unlock()
            subscription.request(.max(1))
        }

        private func terminationReceive(_ input: Other.Output) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = terminationState else {
                unsafe lock.unlock()
                return .none
            }
            let prefixSubscription = prefixState.subscription
            prefixState = .terminal
            terminationState = .terminal
            termination = nil
            triggered = true
            unsafe lock.unlock()
            prefixSubscription?.cancel()
            downstream.receive(completion: .finished)
            return .none
        }

        private func terminationReceive(
            completion: Subscribers.Completion<Other.Failure>
        ) {
            unsafe lock.lock()
            terminationState = .terminal
            termination = nil
            unsafe lock.unlock()
        }
    }
}
