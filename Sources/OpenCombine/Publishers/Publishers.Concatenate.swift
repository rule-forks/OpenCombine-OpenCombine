#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func prepend(
        _ elements: Output...
    ) -> Publishers.Concatenate<Publishers.Sequence<[Output], Failure>, Self> {
        return prepend(elements)
    }

    public func prepend<Elements: Swift.Sequence>(
        _ elements: Elements
    ) -> Publishers.Concatenate<Publishers.Sequence<Elements, Failure>, Self>
    where Output == Elements.Element {
        return prepend(.init(sequence: elements))
    }

    public func prepend<Prefix: Publisher>(
        _ publisher: Prefix
    ) -> Publishers.Concatenate<Prefix, Self>
    where Failure == Prefix.Failure, Output == Prefix.Output {
        return .init(prefix: publisher, suffix: self)
    }

    public func append(
        _ elements: Output...
    ) -> Publishers.Concatenate<Self, Publishers.Sequence<[Output], Failure>> {
        return append(elements)
    }

    public func append<Elements: Swift.Sequence>(
        _ elements: Elements
    ) -> Publishers.Concatenate<Self, Publishers.Sequence<Elements, Failure>>
    where Output == Elements.Element {
        return append(.init(sequence: elements))
    }

    public func append<Suffix: Publisher>(
        _ publisher: Suffix
    ) -> Publishers.Concatenate<Self, Suffix>
    where Suffix.Failure == Failure, Suffix.Output == Output {
        return .init(prefix: self, suffix: publisher)
    }
}

extension Publishers {

    public struct Concatenate<Prefix: Publisher, Suffix: Publisher>: Publisher
    where Prefix.Failure == Suffix.Failure, Prefix.Output == Suffix.Output {
        public typealias Output = Suffix.Output

        public typealias Failure = Suffix.Failure

        public let prefix: Prefix

        public let suffix: Suffix

        public init(prefix: Prefix, suffix: Suffix) {
            self.prefix = prefix
            self.suffix = suffix
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Suffix.Failure == Downstream.Failure, Suffix.Output == Downstream.Input {
            let inner = Inner(downstream: subscriber, suffix: suffix)
            prefix.subscribe(Inner<Downstream>.PrefixSubscriber(inner: inner))
        }
    }
}

extension Publishers.Concatenate: Equatable where Prefix: Equatable, Suffix: Equatable {}

extension Publishers.Concatenate {
    @safe
    fileprivate final class Inner<Downstream: Subscriber>: Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Suffix.Output, Downstream.Failure == Suffix.Failure {
        typealias Input = Suffix.Output

        typealias Failure = Suffix.Failure

        fileprivate struct PrefixSubscriber {
            let inner: Inner<Downstream>
        }

        fileprivate struct SuffixSubscriber {
            let inner: Inner<Downstream>
        }

        private let downstream: Downstream

        private var prefixState = SubscriptionStatus.awaitingSubscription

        private var suffixState = SubscriptionStatus.awaitingSubscription

        private var suffix: Suffix?

        private var pending = Subscribers.Demand.none

        private let lock = unsafe UnfairLock.allocate()

        fileprivate init(downstream: Downstream, suffix: Suffix) {
            self.downstream = downstream
            self.suffix = suffix
        }

        deinit {
            unsafe lock.deallocate()
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            pending += demand
            guard let subscription = prefixState.subscription ?? suffixState.subscription
            else {
                unsafe lock.unlock()
                return
            }
            unsafe lock.unlock()
            subscription.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            let upstreamSubscription =
                prefixState.subscription ?? suffixState.subscription
            prefixState = .terminal
            suffixState = .terminal

            withExtendedLifetime(suffix) {
                suffix = nil
                unsafe lock.unlock()
                upstreamSubscription?.cancel()
            }
        }

        var description: String { return "Concatenate" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }

        private func prefixReceive(subscription: some Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = prefixState else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            prefixState = .subscribed(subscription)
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        private func prefixReceive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = prefixState, pending != .none else {
                unsafe lock.unlock()
                return .none
            }
            pending -= 1
            unsafe lock.unlock()
            let newDemand = downstream.receive(input)
            if newDemand == .none {
                return .none
            }
            unsafe lock.lock()
            pending += newDemand
            unsafe lock.unlock()
            return newDemand
        }

        private func prefixReceive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .subscribed = prefixState else {
                unsafe lock.unlock()
                return
            }
            prefixState = .terminal
            unsafe lock.unlock()
            switch completion {
            case .finished:
                suffix?.subscribe(SuffixSubscriber(inner: self))

            case .failure:
                downstream.receive(completion: completion)
            }
        }

        private func suffixReceive(subscription: some Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = suffixState else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            suffixState = .subscribed(subscription)
            let pending = self.pending
            unsafe lock.unlock()
            if pending != .none {
                subscription.request(pending)
            }
        }

        private func suffixReceive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = suffixState else {
                unsafe lock.unlock()
                return .none
            }
            unsafe lock.unlock()
            return downstream.receive(input)
        }

        private func suffixReceive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .subscribed = suffixState else {
                unsafe lock.unlock()
                return
            }
            prefixState = .terminal
            suffixState = .terminal
            unsafe lock.unlock()
            downstream.receive(completion: completion)
        }
    }
}

extension Publishers.Concatenate.Inner.PrefixSubscriber: Subscriber {

    fileprivate typealias Input = Suffix.Output

    fileprivate typealias Failure = Suffix.Failure

    fileprivate var combineIdentifier: CombineIdentifier {
        return inner.combineIdentifier
    }

    fileprivate func receive(subscription: any Subscription) {
        inner.prefixReceive(subscription: subscription)
    }

    fileprivate func receive(_ input: Input) -> Subscribers.Demand {
        return inner.prefixReceive(input)
    }

    fileprivate func receive(completion: Subscribers.Completion<Failure>) {
        inner.prefixReceive(completion: completion)
    }
}

extension Publishers.Concatenate.Inner.PrefixSubscriber: CustomStringConvertible {
    fileprivate var description: String {
        return inner.description
    }
}

extension Publishers.Concatenate.Inner.PrefixSubscriber: CustomReflectable {
    fileprivate var customMirror: Mirror {
        return inner.customMirror
    }
}

extension Publishers.Concatenate.Inner.PrefixSubscriber: CustomPlaygroundDisplayConvertible {
    fileprivate var playgroundDescription: Any {
        return inner.playgroundDescription
    }
}

extension Publishers.Concatenate.Inner.SuffixSubscriber: Subscriber {

    fileprivate typealias Input = Suffix.Output

    fileprivate typealias Failure = Suffix.Failure

    fileprivate var combineIdentifier: CombineIdentifier {
        return inner.combineIdentifier
    }

    fileprivate func receive(subscription: any Subscription) {
        inner.suffixReceive(subscription: subscription)
    }

    fileprivate func receive(_ input: Input) -> Subscribers.Demand {
        return inner.suffixReceive(input)
    }

    fileprivate func receive(completion: Subscribers.Completion<Failure>) {
        inner.suffixReceive(completion: completion)
    }
}

extension Publishers.Concatenate.Inner.SuffixSubscriber: CustomStringConvertible {
    fileprivate var description: String {
        return inner.description
    }
}

extension Publishers.Concatenate.Inner.SuffixSubscriber: CustomReflectable {
    fileprivate var customMirror: Mirror {
        return inner.customMirror
    }
}

extension Publishers.Concatenate.Inner.SuffixSubscriber: CustomPlaygroundDisplayConvertible {
    fileprivate var playgroundDescription: Any {
        return inner.playgroundDescription
    }
}
