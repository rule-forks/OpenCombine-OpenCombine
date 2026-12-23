#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers.MeasureInterval {
    @safe
    final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Downstream.Input == Context.SchedulerTimeType.Stride,
        Downstream.Failure == Upstream.Failure
    {
        private let lock = unsafe UnfairLock.allocate()

        private let downstream: Downstream

        private let scheduler: Context

        private var state = SubscriptionStatus.awaitingSubscription

        private var last: Context.SchedulerTimeType?

        init(scheduler: Context, downstream: Downstream) {
            self.downstream = downstream
            self.scheduler = scheduler
        }

        deinit {
            unsafe lock.deallocate()
        }
    }
}

extension Publishers.MeasureInterval.Inner {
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
        last = scheduler.now
        unsafe lock.unlock()
        downstream.receive(subscription: self)
    }

    func receive(_: Input) -> Subscribers.Demand {
        unsafe lock.lock()
        guard case .subscribed(let subscription) = state,
            let previousTime = last
        else {
            unsafe lock.unlock()
            return .none
        }
        let now = scheduler.now
        last = now
        unsafe lock.unlock()
        let newDemand = downstream.receive(previousTime.distance(to: now))
        if newDemand > 0 {
            subscription.request(newDemand)
        }
        return .none
    }

    func receive(completion: Subscribers.Completion<Failure>) {
        unsafe lock.lock()
        guard case .subscribed = state else {
            unsafe lock.unlock()
            return
        }
        state = .terminal
        last = nil
        unsafe lock.unlock()
        downstream.receive(completion: completion)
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
        last = nil
        unsafe lock.unlock()
        subscription.cancel()
    }

    var description: String { return "MeasureInterval" }

    var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

    var playgroundDescription: Any { return description }
}
