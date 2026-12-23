#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

@safe
class ZipInnerBase<Downstream: Subscriber>: CustomStringConvertible {
    let description = "Zip"

    private let lock = unsafe UnfairRecursiveLock.allocate()

    private let downstream: Downstream
    private var downstreamDemand = Subscribers.Demand.none
    private var valueIsBeingProcessed = false
    private var value: Downstream.Input?
    private var isFinished = false

    private final var processingValueForChild: any ZipChildSubscription?
    private final var demandReceivedWhileProcessing: Subscribers.Demand?

    init(downstream: Downstream) {
        self.downstream = downstream
    }

    deinit {
        unsafe lock.deallocate()
    }

    var upstreamSubscriptions: [any ZipChildSubscription] {
        abstractMethod()
    }

    func dequeueValue() -> Downstream.Input {
        abstractMethod()
    }
}

extension ZipInnerBase {
    final func receivedSubscription(for child: some ZipChildSubscription) {
        unsafe lock.lock()
        child.state = .active
        let sendSubscriptionDownstream =
            !upstreamSubscriptions
            .contains { $0.state == .waitingForSubscription }
        unsafe lock.unlock()

        if sendSubscriptionDownstream {
            self.sendSubscriptionDownstream()
        }
    }

    final func receivedChildValue(
        child: some ZipChildSubscription,
        _ lockedStoreValue: () -> Void
    ) -> Subscribers.Demand {
        unsafe lock.lock()
        lockedStoreValue()
        defer {
            checkShouldFinish()
            unsafe lock.unlock()
        }
        guard let dequeuedValue = maybeDequeueValue() else {
            return .none
        }
        value = dequeuedValue
        assert(processingValueForChild == nil)
        processingValueForChild = child
        valueIsBeingProcessed = true
        return processValue() ?? .none
    }

    final func receivedCompletion(
        _ completion: Subscribers.Completion<Downstream.Failure>,
        forChild child: some ZipChildSubscription
    ) {
        switch completion {
        case .failure:
            downstream.receive(completion: completion)
            unsafe lock.lock()
            child.state = .failed
            let subscriptionsToCancel = upstreamSubscriptions
            unsafe lock.unlock()
            subscriptionsToCancel.forEach { $0.cancel() }

        case .finished:
            unsafe lock.lock()
            child.state = .finished
            if !valueIsBeingProcessed {
                valueIsBeingProcessed = true
                if processingValueForChild == nil && !areMoreValuesPossible && !isFinished {
                    sendFinishDownstream()
                } else {
                    processValue()
                }
            }
            unsafe lock.unlock()
        }
    }

    private func checkShouldFinish() {
        if processingValueForChild == nil && upstreamSubscriptions.shouldFinish() {
            sendFinishDownstream()
            isFinished = true
        }
    }

    private func maybeDequeueValue() -> Downstream.Input? {
        return hasCompleteValueAvailable ? dequeueValue() : nil
    }

    private func sendSubscriptionDownstream() {
        downstream.receive(subscription: self)
    }

    private var hasCompleteValueAvailable: Bool {
        return upstreamSubscriptions.allSatisfy { $0.hasValue }
    }

    private var areMoreValuesPossible: Bool {
        return
            upstreamSubscriptions
            .allSatisfy { $0.state == .active || $0.hasValue }
    }

    @discardableResult
    private func processValue() -> Subscribers.Demand? {
        assert(valueIsBeingProcessed)

        unsafe lock.lock()
        defer {
            valueIsBeingProcessed = false
            processingValueForChild = nil
            demandReceivedWhileProcessing = nil
            unsafe lock.unlock()
        }

        if let value = self.value {
            if downstreamDemand != .none {
                downstreamDemand -= 1
            }
            let newDemand = downstream.receive(value)
            if newDemand != .none {
                downstreamDemand += newDemand
                demandReceivedWhileProcessing = newDemand
            }
            self.value = nil
        }

        return demandReceivedWhileProcessing
    }

    private func sendRequestUpstream(demand: Subscribers.Demand) {
        unsafe lock.lock()
        let subscriptionsToRequest =
            upstreamSubscriptions
            .filter { $0.childIndex != processingValueForChild?.childIndex }
        unsafe lock.unlock()
        subscriptionsToRequest.forEach { $0.request(demand) }
    }

    private func sendFinishDownstream() {
        downstream.receive(completion: .finished)
        unsafe lock.lock()
        let activeChildren = upstreamSubscriptions.filter { $0.state == .active }
        unsafe lock.unlock()
        activeChildren.forEach { $0.cancel() }
    }
}

extension ZipInnerBase: Subscription {
    final func request(_ demand: Subscribers.Demand) {
        guard demand != .none else {
            emptyDemandRequested()
        }
        unsafe lock.lock()
        downstreamDemand += demand
        sendRequestUpstream(demand: demand)
        if valueIsBeingProcessed {
            demandReceivedWhileProcessing = demand
        } else {
            valueIsBeingProcessed = true
            processValue()
        }
        unsafe lock.unlock()
    }

    final func cancel() {
        unsafe lock.lock()
        let subscriptionsToCancel = upstreamSubscriptions
        unsafe lock.unlock()
        subscriptionsToCancel.forEach { $0.cancel() }
    }
}

private func emptyDemandRequested(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("A subscription takes a demand above none", file: file, line: line)
}
