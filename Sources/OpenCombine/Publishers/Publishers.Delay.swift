#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func delay<Context: Scheduler>(
        for interval: Context.SchedulerTimeType.Stride,
        tolerance: Context.SchedulerTimeType.Stride? = nil,
        scheduler: Context,
        options: Context.SchedulerOptions? = nil
    ) -> Publishers.Delay<Self, Context> {
        return .init(
            upstream: self,
            interval: interval,
            tolerance: tolerance ?? scheduler.minimumTolerance,
            scheduler: scheduler,
            options: options
        )
    }
}

extension Publishers {

    public struct Delay<Upstream: Publisher, Context: Scheduler>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let interval: Context.SchedulerTimeType.Stride

        public let tolerance: Context.SchedulerTimeType.Stride

        public let scheduler: Context

        public let options: Context.SchedulerOptions?

        public init(
            upstream: Upstream,
            interval: Context.SchedulerTimeType.Stride,
            tolerance: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            options: Context.SchedulerOptions? = nil
        ) {
            self.upstream = upstream
            self.interval = interval
            self.tolerance = tolerance
            self.scheduler = scheduler
            self.options = options
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Failure == Downstream.Failure,
            Upstream.Output == Downstream.Input
        {
            let inner = Inner(
                downstream: subscriber,
                interval: interval,
                tolerance: tolerance,
                scheduler: scheduler,
                options: options
            )
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.Delay {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output
        typealias Failure = Upstream.Failure

        private let lock = unsafe UnfairLock.allocate()
        private let downstream: Downstream
        private let interval: Context.SchedulerTimeType.Stride
        private let tolerance: Context.SchedulerTimeType.Stride
        private let scheduler: Context
        private let options: Context.SchedulerOptions?
        private var state = SubscriptionStatus.awaitingSubscription
        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        fileprivate init(
            downstream: Downstream,
            interval: Context.SchedulerTimeType.Stride,
            tolerance: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            options: Context.SchedulerOptions?
        ) {
            self.downstream = downstream
            self.interval = interval
            self.tolerance = tolerance
            self.scheduler = scheduler
            self.options = options
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        private func schedule(_ work: @escaping () -> Void) {
            scheduler
                .schedule(
                    after: scheduler.now.advanced(by: interval),
                    tolerance: tolerance,
                    options: options,
                    work
                )
        }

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
            schedule {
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
            schedule {
                self.scheduledReceive(completion: completion)
            }
        }

        private func scheduledReceive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .pendingTerminal = state else {
                assertionFailure(
                    "This branch should not be reachable! Please report a bug."
                )
                unsafe lock.unlock()
                return
            }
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
    }
}
