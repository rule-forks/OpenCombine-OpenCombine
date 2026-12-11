#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

extension Publisher {
    // swiftlint:disable line_length

    public func throttle<S>(
        for interval: S.SchedulerTimeType.Stride,
        scheduler: S,
        latest: Bool
    ) -> Publishers.Throttle<Self, S>
    where S: Scheduler {
        return .init(
            upstream: self,
            interval: interval,
            scheduler: scheduler,
            latest: latest
        )
    }

    // swiftlint:enable generic_type_name line_length
}

extension Publishers {

    public struct Throttle<Upstream, Context>: Publisher
    where Upstream: Publisher, Context: Scheduler {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let interval: Context.SchedulerTimeType.Stride

        public let scheduler: Context

        public let latest: Bool

        public init(
            upstream: Upstream,
            interval: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            latest: Bool
        ) {

            self.upstream = upstream
            self.interval = interval
            self.scheduler = scheduler
            self.latest = latest
        }

        public func receive<S>(subscriber: S)
        where S: Subscriber, Upstream.Failure == S.Failure, Upstream.Output == S.Input {
            let inner = Inner(
                interval: interval,
                scheduler: scheduler,
                latest: latest,
                downstream: subscriber
            )
            upstream.subscribe(inner)
        }

    }
}

extension Publishers.Throttle {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output
        typealias Failure = Upstream.Failure

        private enum State {
            case awaitingSubscription(Downstream)
            case subscribed(any Subscription, Downstream)
            case pendingTerminal(any Subscription, Downstream)
            case terminal
        }

        private let lock = unsafe UnfairLock.allocate()
        private let interval: Context.SchedulerTimeType.Stride
        private let scheduler: Context
        private let latest: Bool
        private var state: State
        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        private var lastEmissionTime: Context.SchedulerTimeType?

        private var pendingInput: Input?
        private var pendingCompletion: Subscribers.Completion<Failure>?

        private var demand: Subscribers.Demand = .none

        private var lastTime: Context.SchedulerTimeType

        init(
            interval: Context.SchedulerTimeType.Stride,
            scheduler: Context,
            latest: Bool,
            downstream: Downstream
        ) {
            self.state = .awaitingSubscription(downstream)
            self.interval = interval
            self.scheduler = scheduler
            self.latest = latest

            self.lastTime = scheduler.now
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription(let downstream) = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            self.lastTime = scheduler.now

            state = .subscribed(subscription, downstream)
            unsafe lock.unlock()

            subscription.request(.unlimited)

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

            let lastTime = scheduler.now
            self.lastTime = lastTime

            guard demand > .none else {
                unsafe lock.unlock()
                return .none
            }

            let hasScheduledOutput = (pendingInput != nil || pendingCompletion != nil)

            if hasScheduledOutput && latest {
                pendingInput = input
                unsafe lock.unlock()
            } else if !hasScheduledOutput {
                let minimumEmissionTime =
                    lastEmissionTime.map { $0.advanced(by: interval) }

                let emissionTime =
                    minimumEmissionTime.map { Swift.max(lastTime, $0) } ?? lastTime

                demand -= 1

                pendingInput = input
                unsafe lock.unlock()

                let action: () -> Void = { [weak self] in
                    self?.scheduledEmission()
                }

                if emissionTime == lastTime {
                    scheduler.schedule(action)
                } else {
                    scheduler.schedule(after: emissionTime, action)
                }
            } else {
                unsafe lock.unlock()
            }

            return .none
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .subscribed(let subscription, let downstream) = state else {
                unsafe lock.unlock()
                return
            }
            let lastTime = scheduler.now
            self.lastTime = lastTime
            state = .pendingTerminal(subscription, downstream)

            let hasScheduledOutput = (pendingInput != nil || pendingCompletion != nil)

            if hasScheduledOutput && pendingCompletion == nil {
                pendingCompletion = completion
                unsafe lock.unlock()
            } else if !hasScheduledOutput {
                pendingCompletion = completion
                unsafe lock.unlock()

                scheduler.schedule { [weak self] in
                    self?.scheduledEmission()
                }
            } else {
                unsafe lock.unlock()
            }
        }

        private func scheduledEmission() {
            unsafe lock.lock()

            let downstream: Downstream

            switch state {
            case .awaitingSubscription, .terminal:
                unsafe lock.unlock()
                return

            case .subscribed(_, let foundDownstream),
                .pendingTerminal(_, let foundDownstream):
                downstream = foundDownstream
            }

            if self.pendingInput != nil && self.pendingCompletion == nil {
                lastEmissionTime = scheduler.now
            }

            let pendingInput = self.pendingInput.take()
            let pendingCompletion = self.pendingCompletion.take()

            if pendingCompletion != nil {
                state = .terminal
            }

            unsafe lock.unlock()

            unsafe downstreamLock.lock()

            let newDemand: Subscribers.Demand
            if let input = pendingInput {
                newDemand = downstream.receive(input)
            } else {
                newDemand = .none
            }

            if let completion = pendingCompletion {
                downstream.receive(completion: completion)
            }
            unsafe downstreamLock.unlock()

            guard newDemand > 0 else { return }
            unsafe self.lock.lock()
            demand += newDemand
            unsafe self.lock.unlock()
        }

        func request(_ demand: Subscribers.Demand) {
            guard demand > 0 else { return }
            unsafe lock.lock()
            guard case .subscribed = state else {
                unsafe lock.unlock()
                return
            }
            self.demand += demand
            unsafe lock.unlock()
        }

        func cancel() {
            unsafe lock.lock()

            let subscription: any Subscription?
            switch state {
            case .subscribed(let existingSubscription, _),
                .pendingTerminal(let existingSubscription, _):
                subscription = existingSubscription

            case .awaitingSubscription, .terminal:
                subscription = nil
            }

            state = .terminal
            unsafe lock.unlock()

            subscription?.cancel()
        }

        var description: String { return "Throttle" }

        var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

        var playgroundDescription: Any { return description }
    }
}
