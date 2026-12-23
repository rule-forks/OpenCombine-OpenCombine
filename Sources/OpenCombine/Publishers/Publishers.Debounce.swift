#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func debounce<Context: Scheduler>(
        for dueTime: Context.SchedulerTimeType.Stride,
        scheduler: Context,
        options: Context.SchedulerOptions? = nil
    ) -> Publishers.Debounce<Self, Context> {
        return .init(
            upstream: self,
            dueTime: dueTime,
            scheduler: scheduler,
            options: options
        )
    }
}

extension Publishers {

    public struct Debounce<Upstream: Publisher, Context: Scheduler>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let dueTime: Context.SchedulerTimeType.Stride

        public let scheduler: Context

        public let options: Context.SchedulerOptions?

        public init(
            upstream: Upstream,
            dueTime: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            options: Context.SchedulerOptions?
        ) {
            self.upstream = upstream
            self.dueTime = dueTime
            self.scheduler = scheduler
            self.options = options
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Failure == Failure, Downstream.Input == Output {
            let inner = Inner(
                downstream: subscriber,
                dueTime: dueTime,
                scheduler: scheduler,
                options: options
            )
            upstream.subscribe(inner)
        }
    }
}

extension Publishers.Debounce {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Upstream.Output == Downstream.Input,
        Upstream.Failure == Downstream.Failure
    {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private typealias Generation = UInt64

        private enum CancellerState {
            case pending
            case active(any Cancellable)

            fileprivate func cancel() {
                if case .active(let cancellable) = self {
                    cancellable.cancel()
                }
            }
        }

        private let lock = unsafe UnfairLock.allocate()

        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        private let downstream: Downstream

        private let dueTime: Context.SchedulerTimeType.Stride

        private let scheduler: Context

        private let options: Context.SchedulerOptions?

        private var state = SubscriptionStatus.awaitingSubscription

        private var currentCancellers = [Generation: CancellerState]()

        private var currentValue: Output?

        private var currentGeneration: Generation = 0

        private var downstreamDemand = Subscribers.Demand.none

        init(
            downstream: Downstream,
            dueTime: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            options: Context.SchedulerOptions?
        ) {
            self.downstream = downstream
            self.dueTime = dueTime
            self.scheduler = scheduler
            self.options = options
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
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            downstream.receive(subscription: self)
            unsafe downstreamLock.unlock()
            subscription.request(.unlimited)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = state else {
                unsafe lock.unlock()
                return .none
            }
            currentGeneration += 1
            let generation = currentGeneration
            currentValue = input
            let due = scheduler.now.advanced(by: dueTime)
            let previousCancellers = self.currentCancellers.take()
            currentCancellers[generation] = .pending
            unsafe lock.unlock()
            let newCanceller = scheduler.schedule(
                after: due,
                interval: dueTime,
                tolerance: scheduler.minimumTolerance,
                options: options
            ) {
                self.due(generation: generation)
            }
            unsafe lock.lock()
            currentCancellers[generation] = .active(newCanceller)
            unsafe lock.unlock()
            for canceller in previousCancellers.values {
                canceller.cancel()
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
            let previousCancellers = currentCancellers.take()
            unsafe lock.unlock()
            for canceller in previousCancellers.values {
                canceller.cancel()
            }
            scheduler.schedule {
                unsafe self.downstreamLock.lock()
                self.downstream.receive(completion: completion)
                unsafe self.downstreamLock.unlock()
            }
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            guard case .subscribed = state else {
                unsafe lock.unlock()
                return
            }
            downstreamDemand += demand
            unsafe lock.unlock()
        }

        func cancel() {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = state else {
                unsafe lock.unlock()
                return
            }
            state = .terminal
            let previousCancellers = currentCancellers.take()
            unsafe lock.unlock()
            for canceller in previousCancellers.values {
                canceller.cancel()
            }
            subscription.cancel()
        }

        var description: String { return "Debounce" }

        var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("downstreamDemand", downstreamDemand),
                ("currentValue", currentValue as Any),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }

        private func due(generation: Generation) {
            unsafe lock.lock()
            guard case .subscribed = state else {
                unsafe lock.unlock()
                return
            }

            guard generation == currentGeneration, let value = currentValue else {
                let canceller = currentCancellers[generation]
                unsafe lock.unlock()
                canceller?.cancel()
                return
            }

            guard let canceller = currentCancellers[generation].take() else {
                unsafe lock.unlock()
                return
            }

            let hasAnyDemand = downstreamDemand != .none
            if hasAnyDemand {
                downstreamDemand -= 1
            }

            unsafe lock.unlock()
            canceller.cancel()

            guard hasAnyDemand else { return }

            unsafe downstreamLock.lock()
            let newDemand = downstream.receive(value)
            unsafe downstreamLock.unlock()

            if newDemand == .none { return }

            unsafe lock.lock()
            downstreamDemand += newDemand
            unsafe lock.unlock()
        }
    }
}
