#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers.ReceiveOn {
    @safe
    final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        private let lock = unsafe UnfairLock.allocate()
        private let downstream: Downstream
        private let scheduler: Context
        private let options: Context.SchedulerOptions?
        private var state = SubscriptionStatus.awaitingSubscription
        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        init(
            scheduler: Context,
            downstream: Downstream,
            options: Context.SchedulerOptions?
        ) {
            self.downstream = downstream
            self.scheduler = scheduler
            self.options = options
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }
    }
}

extension Publishers.ReceiveOn.Inner {
    typealias Input = Upstream.Output

    typealias Failure = Upstream.Failure

    func receive(subscription: any Subscription) {
        unsafe lock.lock()
        guard case .awaitingSubscription = state else {
            unsafe lock.unlock()
            subscription.cancel()
            return
        }
        state = .subscribed(subscription)
        unsafe lock.unlock()
        unsafe downstreamLock.lock()
        downstream.receive(subscription: self)
        unsafe downstreamLock.unlock()
    }

    func receive(_ input: Input) -> Subscribers.Demand {
        unsafe lock.lock()
        guard case .subscribed = state else {
            unsafe lock.unlock()
            return .none
        }
        unsafe lock.unlock()
        scheduler.schedule(options: options) {
            self.scheduledReceive(input)
        }
        return .none
    }

    private func scheduledReceive(_ input: Input) {
        unsafe lock.lock()
        guard state.subscription != nil else {
            unsafe lock.unlock()
            return
        }
        unsafe lock.unlock()
        unsafe downstreamLock.lock()
        let newDemand = downstream.receive(input)
        unsafe downstreamLock.unlock()
        if newDemand == .none { return }
        unsafe lock.lock()
        let subscription = state.subscription
        unsafe lock.unlock()
        subscription?.request(newDemand)
    }

    func receive(completion: Subscribers.Completion<Failure>) {
        unsafe lock.lock()
        guard case .subscribed(let subscription) = state else {
            unsafe lock.unlock()
            return
        }
        state = .pendingTerminal(subscription)
        unsafe lock.unlock()
        scheduler.schedule(options: options) {
            self.scheduledReceive(completion: completion)
        }
    }

    private func scheduledReceive(completion: Subscribers.Completion<Failure>) {
        unsafe lock.lock()
        state = .terminal
        unsafe lock.unlock()
        unsafe downstreamLock.lock()
        downstream.receive(completion: completion)
        unsafe downstreamLock.unlock()
    }

    func request(_ demand: Subscribers.Demand) {
        unsafe lock.lock()
        guard case .subscribed(let subscription) = state else {
            unsafe lock.unlock()
            return
        }
        unsafe lock.unlock()
        subscription.request(demand)
    }

    func cancel() {
        unsafe lock.lock()
        guard case .subscribed(let subscription) = state else {
            unsafe lock.unlock()
            return
        }
        state = .terminal
        unsafe lock.unlock()
        subscription.cancel()
    }

    var description: String { return "ReceiveOn" }

    var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

    var playgroundDescription: Any { return description }
}
