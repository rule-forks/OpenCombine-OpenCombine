#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Subscribers {

    @safe
    public final class Sink<Input, Failure: Swift.Error>: Subscriber,
        Cancellable,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    {

        public var receiveValue: (Input) -> Void

        public var receiveCompletion: (Subscribers.Completion<Failure>) -> Void

        private var status = SubscriptionStatus.awaitingSubscription

        private let lock = unsafe UnfairLock.allocate()

        public var description: String { return "Sink" }

        public var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        public var playgroundDescription: Any { return description }

        public init(
            receiveCompletion: @escaping (Subscribers.Completion<Failure>) -> Void,
            receiveValue: @escaping ((Input) -> Void)
        ) {
            self.receiveCompletion = receiveCompletion
            self.receiveValue = receiveValue
        }

        deinit {
            unsafe lock.deallocate()
        }

        public func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = status else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            status = .subscribed(subscription)
            unsafe lock.unlock()
            subscription.request(.unlimited)
        }

        public func receive(_ value: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            let receiveValue = self.receiveValue
            unsafe lock.unlock()
            receiveValue(value)
            return .none
        }

        public func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            status = .terminal
            let receiveCompletion = self.receiveCompletion
            self.receiveCompletion = { _ in }

            withExtendedLifetime(receiveValue) {
                receiveValue = { _ in }
                unsafe lock.unlock()
            }

            receiveCompletion(completion)
        }

        public func cancel() {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = status else {
                unsafe lock.unlock()
                return
            }
            status = .terminal

            withExtendedLifetime((receiveValue, receiveCompletion)) {
                receiveCompletion = { _ in }
                receiveValue = { _ in }
                unsafe lock.unlock()
            }
            subscription.cancel()
        }
    }
}

extension Publisher {

    public func sink(
        receiveCompletion: @escaping (Subscribers.Completion<Failure>) -> Void,
        receiveValue: @escaping ((Output) -> Void)
    ) -> AnyCancellable {
        let subscriber = Subscribers.Sink<Output, Failure>(
            receiveCompletion: receiveCompletion,
            receiveValue: receiveValue
        )
        subscribe(subscriber)
        return AnyCancellable(subscriber)
    }
}

extension Publisher where Failure == Never {

    public func sink(
        receiveValue: @escaping (Output) -> Void
    ) -> AnyCancellable {
        let subscriber = Subscribers.Sink<Output, Failure>(
            receiveCompletion: { _ in },
            receiveValue: receiveValue
        )
        subscribe(subscriber)
        return AnyCancellable(subscriber)
    }
}
