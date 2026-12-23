#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif
@safe

internal final class SubjectSubscriber<Downstream: Subject>: Subscriber,
    CustomStringConvertible,
    CustomReflectable,
    CustomPlaygroundDisplayConvertible,
    Subscription
{
    private let lock = unsafe UnfairLock.allocate()
    private weak var downstreamSubject: Downstream?
    private var upstreamSubscription: any Subscription?

    internal init(_ parent: Downstream) {
        self.downstreamSubject = parent
    }

    deinit {
        unsafe lock.deallocate()
    }
}

extension SubjectSubscriber {

    private var isCancelled: Bool { return downstreamSubject == nil }

    internal func receive(subscription: any Subscription) {
        unsafe lock.lock()
        guard upstreamSubscription == nil, let subject = downstreamSubject else {
            unsafe lock.unlock()
            return
        }
        upstreamSubscription = subscription
        unsafe lock.unlock()
        subject.send(subscription: self)
    }

    internal func receive(_ input: Downstream.Output) -> Subscribers.Demand {
        unsafe lock.lock()
        guard let subject = downstreamSubject, upstreamSubscription != nil else {
            unsafe lock.unlock()
            return .none
        }
        unsafe lock.unlock()
        subject.send(input)
        return .none
    }

    internal func receive(completion: Subscribers.Completion<Downstream.Failure>) {
        unsafe lock.lock()
        guard let subject = downstreamSubject, upstreamSubscription != nil else {
            unsafe lock.unlock()
            return
        }
        unsafe lock.unlock()
        subject.send(completion: completion)
        downstreamSubject = nil
    }

    internal var description: String { return "Subject" }

    internal var playgroundDescription: Any { return description }

    internal var customMirror: Mirror {
        let children: [Mirror.Child] = [
            ("downstreamSubject", downstreamSubject as Any),
            ("upstreamSubscription", upstreamSubscription as Any),
            ("subject", downstreamSubject as Any),
        ]
        return Mirror(self, children: children)
    }

    internal func request(_ demand: Subscribers.Demand) {
        unsafe lock.lock()
        guard let subscription = upstreamSubscription else {
            unsafe lock.unlock()
            return
        }
        unsafe lock.unlock()
        subscription.request(demand)
    }

    internal func cancel() {
        unsafe lock.lock()
        guard !isCancelled, let subscription = upstreamSubscription else {
            unsafe lock.unlock()
            return
        }
        upstreamSubscription = nil
        downstreamSubject = nil
        unsafe lock.unlock()
        subscription.cancel()
    }
}
