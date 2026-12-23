#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

@safe
internal class ReduceProducer<
    Downstream: Subscriber,
    Input,
    Output,
    UpstreamFailure: Swift.Error,
    Reducer
>: CustomStringConvertible,
    CustomReflectable
where Downstream.Input == Output {
    internal final var result: Output?

    private let initial: Output?

    internal final let reduce: Reducer

    private var status = SubscriptionStatus.awaitingSubscription

    private let downstream: Downstream

    private let lock = unsafe UnfairLock.allocate()

    private var downstreamRequested = false

    private var cancelled = false

    private var completed = false

    private var upstreamCompleted = false

    internal init(downstream: Downstream, initial: Output?, reduce: Reducer) {
        self.downstream = downstream
        self.initial = initial
        self.result = initial
        self.reduce = reduce
    }

    deinit {
        unsafe lock.deallocate()
    }

    internal func receive(
        newValue: Input
    ) -> PartialCompletion<Void, Downstream.Failure> {
        abstractMethod()
    }

    internal var description: String {
        abstractMethod()
    }

    internal var customMirror: Mirror {
        unsafe lock.lock()
        defer { unsafe lock.unlock() }
        let children: [Mirror.Child] = [
            ("downstream", downstream),
            ("result", result as Any),
            ("initial", initial as Any),
            ("status", status),
        ]
        return Mirror(self, children: children)
    }
}

extension ReduceProducer {
    private func receiveFinished() {
        guard !cancelled, !completed, !upstreamCompleted else {
            unsafe lock.unlock()
            assertionFailure("The subscription should have been terminated by now")
            return
        }
        upstreamCompleted = true
        if downstreamRequested {
            self.completed = true
        }
        let completed = self.completed
        let result = self.result
        unsafe lock.unlock()

        if completed {
            sendResultAndFinish(result)
        }
    }

    private func receiveFailure(_ failure: UpstreamFailure) {
        guard !cancelled, !completed, !upstreamCompleted else {
            unsafe lock.unlock()
            assertionFailure("The subscription should have been terminated by now")
            return
        }
        upstreamCompleted = true
        completed = true
        unsafe lock.unlock()
        guard let failure = failure as? Downstream.Failure else {
            preconditionFailure("Failure is not Downstream.Failure")
        }
        downstream.receive(completion: .failure(failure))
    }

    private func sendResultAndFinish(_ result: Output?) {
        assert(completed && upstreamCompleted)
        if let result {
            _ = downstream.receive(result)
        }
        downstream.receive(completion: .finished)
    }
}

extension ReduceProducer: Subscriber {
    internal func receive(subscription: any Subscription) {
        unsafe lock.lock()
        guard case .awaitingSubscription = status else {
            unsafe lock.unlock()
            subscription.cancel()
            return
        }
        status = .subscribed(subscription)
        unsafe lock.unlock()
        downstream.receive(subscription: self)
        subscription.request(.unlimited)
    }

    internal func receive(_ input: Input) -> Subscribers.Demand {
        unsafe lock.lock()
        guard case .subscribed(let subscription) = status else {
            unsafe lock.unlock()
            return .none
        }
        unsafe lock.unlock()

        switch self.receive(newValue: input) {
        case .continue:
            break

        case .finished:
            unsafe lock.lock()
            upstreamCompleted = true
            let downstreamRequested = self.downstreamRequested
            if downstreamRequested {
                completed = true
            }
            status = .terminal
            let result = self.result
            unsafe lock.unlock()

            subscription.cancel()

            guard downstreamRequested else { break }

            sendResultAndFinish(result)

        case .failure(let error):
            unsafe lock.lock()
            upstreamCompleted = true
            completed = true
            status = .terminal
            unsafe lock.unlock()

            subscription.cancel()
            downstream.receive(completion: .failure(error))
        }

        return .none
    }

    internal func receive(completion: Subscribers.Completion<UpstreamFailure>) {
        unsafe lock.lock()
        guard case .subscribed = status else {
            unsafe lock.unlock()
            return
        }
        status = .terminal
        switch completion {
        case .finished:
            receiveFinished()

        case .failure(let error):
            receiveFailure(error)
        }
    }
}

extension ReduceProducer: Subscription {
    internal func request(_ demand: Subscribers.Demand) {
        demand.assertNonZero()
        unsafe lock.lock()
        guard !downstreamRequested, !cancelled, !completed else {
            unsafe lock.unlock()
            return
        }
        downstreamRequested = true
        guard upstreamCompleted else {
            unsafe lock.unlock()
            return
        }
        completed = true
        let result = self.result
        unsafe lock.unlock()
        sendResultAndFinish(result)
    }

    internal func cancel() {
        unsafe lock.lock()
        guard case .subscribed(let subscription) = status else {
            unsafe lock.unlock()
            return
        }
        cancelled = true
        status = .terminal
        unsafe lock.unlock()
        subscription.cancel()
    }
}

extension ReduceProducer: CustomPlaygroundDisplayConvertible {
    internal var playgroundDescription: Any { return description }
}
