#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

@safe
internal class FilterProducer<
    Downstream: Subscriber,
    Input,
    Output,
    UpstreamFailure: Swift.Error,
    Filter
>: CustomStringConvertible,
    CustomReflectable
where Downstream.Input == Output {
    internal final let filter: Filter

    internal final let downstream: Downstream

    private let lock = unsafe UnfairLock.allocate()

    private var state = State.awaitingSubscription

    internal init(downstream: Downstream, filter: Filter) {
        self.downstream = downstream
        self.filter = filter
    }

    deinit {
        unsafe lock.deallocate()
    }

    internal func receive(
        newValue: Input
    ) -> PartialCompletion<Output?, Downstream.Failure> {
        abstractMethod()
    }

    internal var description: String {
        abstractMethod()
    }

    internal var customMirror: Mirror {
        let children = CollectionOfOne<Mirror.Child>(("downstream", downstream))
        return Mirror(self, children: children)
    }
}

extension FilterProducer {
    private enum State {
        case awaitingSubscription
        case connected(any Subscription)
        case completed
    }
}

extension FilterProducer: Subscriber {

    internal func receive(subscription: any Subscription) {
        unsafe lock.lock()
        guard case .awaitingSubscription = state else {
            unsafe lock.unlock()
            subscription.cancel()
            return
        }
        state = .connected(subscription)
        unsafe lock.unlock()
        downstream.receive(subscription: self)
    }

    internal func receive(_ input: Input) -> Subscribers.Demand {
        unsafe lock.lock()
        switch state {
        case .awaitingSubscription:
            unsafe lock.unlock()
            valueBeforeSubscription()

        case .completed:
            unsafe lock.unlock()

        case .connected(let subscription):
            unsafe lock.unlock()
            switch receive(newValue: input) {
            case .continue(let output?):
                return downstream.receive(output)

            case .continue(nil):
                return .max(1)

            case .finished:
                unsafe lock.lock()
                state = .completed
                unsafe lock.unlock()
                subscription.cancel()
                downstream.receive(completion: .finished)

            case .failure(let error):
                unsafe lock.lock()
                state = .completed
                unsafe lock.unlock()
                subscription.cancel()
                downstream.receive(completion: .failure(error))
            }
        }

        return .none
    }

    internal func receive(completion: Subscribers.Completion<UpstreamFailure>) {
        unsafe lock.lock()
        switch state {
        case .awaitingSubscription:
            unsafe lock.unlock()
            completionReceivedBeforeSubscription()

        case .completed:
            unsafe lock.unlock()
            return

        case .connected:
            state = .completed
            unsafe lock.unlock()
            switch completion {
            case .finished:
                downstream.receive(completion: .finished)

            case .failure(let failure):
                guard let failure = failure as? Downstream.Failure else {
                    preconditionFailure("Failure is not Downstream.Failure")
                }
                downstream.receive(completion: .failure(failure))
            }
        }
    }
}

extension FilterProducer: Subscription {

    internal func request(_ demand: Subscribers.Demand) {
        demand.assertNonZero()
        unsafe lock.lock()
        switch state {
        case .awaitingSubscription:
            unsafe lock.unlock()
            requestReceivedBeforeSubscription()

        case .completed:
            unsafe lock.unlock()
            return

        case .connected(let subscription):
            unsafe lock.unlock()
            subscription.request(demand)
        }
    }

    internal func cancel() {
        unsafe lock.lock()
        guard case .connected(let subscription) = state else {
            state = .completed
            unsafe lock.unlock()
            return
        }
        state = .completed
        unsafe lock.unlock()
        subscription.cancel()
    }
}

extension FilterProducer: CustomPlaygroundDisplayConvertible {
    internal var playgroundDescription: Any { return description }
}

private func valueBeforeSubscription(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("Invalid state: Received value before receiving subscription", file: file, line: line)
}

private func completionReceivedBeforeSubscription(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("Invalid state: Received completion before receiving subscription", file: file, line: line)
}

private func requestReceivedBeforeSubscription(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("Invalid state: Received request before sending subscription", file: file, line: line)
}
