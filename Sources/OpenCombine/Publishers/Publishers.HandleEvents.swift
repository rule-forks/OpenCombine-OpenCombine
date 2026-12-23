#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func handleEvents(
        receiveSubscription: ((any Subscription) -> Void)? = nil,
        receiveOutput: ((Output) -> Void)? = nil,
        receiveCompletion: ((Subscribers.Completion<Failure>) -> Void)? = nil,
        receiveCancel: (() -> Void)? = nil,
        receiveRequest: ((Subscribers.Demand) -> Void)? = nil
    ) -> Publishers.HandleEvents<Self> {
        return .init(
            upstream: self,
            receiveSubscription: receiveSubscription,
            receiveOutput: receiveOutput,
            receiveCompletion: receiveCompletion,
            receiveCancel: receiveCancel,
            receiveRequest: receiveRequest
        )
    }
}

extension Publishers {

    public struct HandleEvents<Upstream: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public var receiveSubscription: ((any Subscription) -> Void)?

        public var receiveOutput: ((Upstream.Output) -> Void)?

        public var receiveCompletion: ((Subscribers.Completion<Upstream.Failure>) -> Void)?

        public var receiveCancel: (() -> Void)?

        public var receiveRequest: ((Subscribers.Demand) -> Void)?

        public init(
            upstream: Upstream,
            receiveSubscription: ((any Subscription) -> Void)? = nil,
            receiveOutput: ((Output) -> Void)? = nil,
            receiveCompletion: ((Subscribers.Completion<Failure>) -> Void)? = nil,
            receiveCancel: (() -> Void)? = nil,
            receiveRequest: ((Subscribers.Demand) -> Void)?
        ) {
            self.upstream = upstream
            self.receiveSubscription = receiveSubscription
            self.receiveOutput = receiveOutput
            self.receiveCompletion = receiveCompletion
            self.receiveCancel = receiveCancel
            self.receiveRequest = receiveRequest
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Failure == Downstream.Failure,
            Upstream.Output == Downstream.Input
        {
            let inner = Inner(self, downstream: subscriber)
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.HandleEvents {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output
        typealias Failure = Upstream.Failure

        private var status = SubscriptionStatus.awaitingSubscription
        private let lock = unsafe UnfairLock.allocate()
        fileprivate var receiveSubscription: ((any Subscription) -> Void)?
        fileprivate var receiveOutput: ((Upstream.Output) -> Void)?
        fileprivate var receiveCompletion: ((Subscribers.Completion<Upstream.Failure>) -> Void)?
        fileprivate var receiveCancel: (() -> Void)?
        fileprivate var receiveRequest: ((Subscribers.Demand) -> Void)?
        private let downstream: Downstream

        init(_ events: Publishers.HandleEvents<Upstream>, downstream: Downstream) {
            self.receiveSubscription = events.receiveSubscription
            self.receiveOutput = events.receiveOutput
            self.receiveCompletion = events.receiveCompletion
            self.receiveCancel = events.receiveCancel
            self.receiveRequest = events.receiveRequest
            self.downstream = downstream
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            if let receiveSubscription = self.receiveSubscription {
                unsafe lock.unlock()
                receiveSubscription(subscription)
                unsafe lock.lock()
            }
            guard case .awaitingSubscription = status else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            status = .subscribed(subscription)
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            if let receiveOutput = self.receiveOutput {
                unsafe lock.unlock()
                receiveOutput(input)
            } else {
                unsafe lock.unlock()
            }
            let newDemand = downstream.receive(input)
            if newDemand == .none {
                return newDemand
            }
            unsafe lock.lock()
            if let receiveRequest = self.receiveRequest {
                unsafe lock.unlock()
                receiveRequest(newDemand)
            } else {
                unsafe lock.unlock()
            }
            return newDemand
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            if let receiveCompletion = self.receiveCompletion {
                unsafe lock.unlock()
                receiveCompletion(completion)
                unsafe lock.lock()
            }
            lockedTerminate()
            unsafe lock.unlock()
            downstream.receive(completion: completion)
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            if let receiveRequest = self.receiveRequest {
                unsafe lock.unlock()
                receiveRequest(demand)
                unsafe lock.lock()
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
            if let receiveCancel = self.receiveCancel {
                unsafe lock.unlock()
                receiveCancel()
                unsafe lock.lock()
            }
            guard case .subscribed(let subscription) = status else {
                unsafe lock.unlock()
                return
            }
            lockedTerminate()
            unsafe lock.unlock()
            subscription.cancel()
        }

        var description: String { return "HandleEvents" }

        var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

        var playgroundDescription: Any { return description }

        private func lockedTerminate() {
            receiveSubscription = nil
            receiveOutput = nil
            receiveCompletion = nil
            receiveCancel = nil
            receiveRequest = nil
            status = .terminal
        }
    }
}
