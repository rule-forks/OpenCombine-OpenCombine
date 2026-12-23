#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func timeout<Context: Scheduler>(
        _ interval: Context.SchedulerTimeType.Stride,
        scheduler: Context,
        options: Context.SchedulerOptions? = nil,
        customError: (() -> Failure)? = nil
    ) -> Publishers.Timeout<Self, Context> {
        return .init(
            upstream: self,
            interval: interval,
            scheduler: scheduler,
            options: options,
            customError: customError
        )
    }
}

extension Publishers {

    public struct Timeout<Upstream: Publisher, Context: Scheduler>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let interval: Context.SchedulerTimeType.Stride

        public let scheduler: Context

        public let options: Context.SchedulerOptions?

        public let customError: (() -> Upstream.Failure)?

        public init(
            upstream: Upstream,
            interval: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            options: Context.SchedulerOptions?,
            customError: (() -> Publishers.Timeout<Upstream, Context>.Failure)?
        ) {
            self.upstream = upstream
            self.interval = interval
            self.scheduler = scheduler
            self.options = options
            self.customError = customError
        }

        public func receive<Downsteam: Subscriber>(subscriber: Downsteam)
        where Downsteam.Failure == Failure, Downsteam.Input == Output {
            let inner = Inner(
                downstream: subscriber,
                interval: interval,
                scheduler: scheduler,
                options: options,
                customError: customError
            )
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.Timeout {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let lock = unsafe UnfairLock.allocate()

        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        private let downstream: Downstream

        private let interval: Context.SchedulerTimeType.Stride

        private let scheduler: Context

        private let options: Context.SchedulerOptions?

        private let customError: (() -> Upstream.Failure)?

        private var state = SubscriptionStatus.awaitingSubscription

        private var didTimeout = false

        private var timer: AnyCancellable?

        private var initialDemand = false

        init(
            downstream: Downstream,
            interval: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            options: Context.SchedulerOptions?,
            customError: (() -> Upstream.Failure)?
        ) {
            self.downstream = downstream
            self.interval = interval
            self.scheduler = scheduler
            self.options = options
            self.customError = customError
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .subscribed(subscription)
            timer = timeoutClock()
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            downstream.receive(subscription: self)
            unsafe downstreamLock.unlock()
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard !didTimeout, case .subscribed = state else {
                unsafe lock.unlock()
                return .none
            }
            timer?.cancel()
            didTimeout = false
            timer = timeoutClock()
            unsafe lock.unlock()
            scheduler.schedule(options: options) {
                self.scheduledReceive(input)
            }
            return .none
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .subscribed = state else {
                unsafe lock.unlock()
                return
            }
            timer?.cancel()
            unsafe lock.unlock()
            scheduler.schedule(options: options) {
                self.scheduledReceive(completion: completion)
            }
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = state else {
                unsafe lock.unlock()
                return
            }
            if !initialDemand {
                timer = timeoutClock()
                initialDemand = true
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
            timer?.cancel()
            subscription.cancel()
        }

        var description: String { return "Timeout" }

        var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

        var playgroundDescription: Any { return description }

        private func timedOut() {
            unsafe lock.lock()
            guard !didTimeout, case .subscribed(let subscription) = state else {
                unsafe lock.unlock()
                return
            }
            didTimeout = true
            state = .terminal
            unsafe lock.unlock()
            subscription.cancel()
            unsafe downstreamLock.lock()
            downstream
                .receive(completion: customError.map { .failure($0()) } ?? .finished)
            unsafe downstreamLock.unlock()
        }

        private func timeoutClock() -> AnyCancellable {
            let cancellable =
                scheduler
                .schedule(
                    after: scheduler.now.advanced(by: interval),
                    interval: interval,
                    tolerance: scheduler.minimumTolerance,
                    options: options,
                    timedOut
                )
            return AnyCancellable(cancellable.cancel)
        }

        private func scheduledReceive(_ input: Input) {
            unsafe lock.lock()
            guard !didTimeout, case .subscribed(let subscription) = state else {
                unsafe lock.unlock()
                return
            }
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            let newDemand = downstream.receive(input)
            unsafe downstreamLock.unlock()
            if newDemand != .none {
                subscription.request(newDemand)
            }
        }

        private func scheduledReceive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .subscribed = state else {
                unsafe lock.unlock()
                return
            }
            state = .terminal
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            downstream.receive(completion: completion)
            unsafe downstreamLock.unlock()
        }
    }
}
