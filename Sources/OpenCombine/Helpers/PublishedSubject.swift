#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif
@safe

internal final class PublishedSubject<Output>: Subject {

    private let lock = unsafe UnfairLock.allocate()

    private var downstreams = ConduitList<Output, Failure>.empty

    private var currentValue: Output

    private var upstreamSubscriptions: [any Subscription] = []

    private var hasAnyDownstreamDemand = false

    private var changePublisher: ObservableObjectPublisher?

    internal init(_ value: Output) {
        self.currentValue = value
    }

    deinit {
        for subscription in upstreamSubscriptions {
            subscription.cancel()
        }
        unsafe lock.deallocate()
    }
}
@safe

extension PublishedSubject {

    @safe
    fileprivate final class Conduit<Downstream: Subscriber>: ConduitBase<Output, Failure>,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Output, Downstream.Failure == Never {
        fileprivate var parent: PublishedSubject?

        fileprivate var downstream: Downstream?

        fileprivate var demand = Subscribers.Demand.none

        private var lock = unsafe UnfairLock.allocate()

        private var downstreamLock = unsafe UnfairRecursiveLock.allocate()

        private var deliveredCurrentValue = false

        fileprivate init(
            parent: PublishedSubject,
            downstream: Downstream
        ) {
            self.parent = parent
            self.downstream = downstream
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        override func offer(_ output: Output) {
            unsafe lock.lock()
            guard demand > 0, let downstream = self.downstream else {
                deliveredCurrentValue = false
                unsafe lock.unlock()
                return
            }
            demand -= 1
            deliveredCurrentValue = true
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            let newDemand = downstream.receive(output)
            unsafe downstreamLock.unlock()
            guard newDemand > 0 else { return }
            unsafe lock.lock()
            demand += newDemand
            unsafe lock.unlock()
        }

        override func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            guard let downstream = self.downstream else {
                unsafe lock.unlock()
                return
            }
            if deliveredCurrentValue {
                self.demand += demand
                unsafe lock.unlock()
                return
            }

            self.demand += demand
            deliveredCurrentValue = true
            if let currentValue = self.parent?.value {
                self.demand -= 1
                unsafe lock.unlock()
                unsafe downstreamLock.lock()
                let newDemand = downstream.receive(currentValue)
                unsafe downstreamLock.unlock()
                guard newDemand > 0 else { return }
                unsafe lock.lock()
                self.demand += newDemand
            }
            unsafe lock.unlock()
        }

        override func cancel() {
            unsafe lock.lock()
            if self.downstream == nil {
                unsafe lock.unlock()
                return
            }
            self.downstream = nil
            let parent = self.parent.take()
            unsafe lock.unlock()
            parent?.disassociate(self)
        }
    }
}

extension PublishedSubject.Conduit {
    fileprivate var description: String { return "PublishedSubject" }

    fileprivate var customMirror: Mirror {
        unsafe lock.lock()
        defer { unsafe lock.unlock() }
        let children: [Mirror.Child] = [
            ("parent", parent as Any),
            ("downstream", downstream as Any),
            ("demand", demand),
            ("subject", parent as Any),
        ]
        return Mirror(self, children: children)
    }

    fileprivate var playgroundDescription: Any { return description }
}

extension PublishedSubject {

    internal typealias Failure = Never

    internal var value: Output {
        get {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            return currentValue
        }
        set {
            send(newValue)
        }
    }

    internal var objectWillChange: ObservableObjectPublisher? {
        get {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            return changePublisher
        }
        set {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            changePublisher = newValue
        }
    }

    internal func send(subscription: any Subscription) {
        unsafe lock.lock()
        upstreamSubscriptions.append(subscription)
        unsafe lock.unlock()
        subscription.request(.unlimited)
    }

    internal func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Input == Output, Downstream.Failure == Never {
        unsafe lock.lock()
        let conduit = Conduit(parent: self, downstream: subscriber)
        downstreams.insert(conduit)
        unsafe lock.unlock()
        subscriber.receive(subscription: conduit)
    }

    internal func send(_ input: Output) {
        unsafe lock.lock()
        let downstreams = self.downstreams
        let changePublisher = self.changePublisher
        unsafe lock.unlock()
        changePublisher?.send()
        downstreams.forEach { conduit in
            conduit.offer(input)
        }
        unsafe lock.lock()
        currentValue = input
        unsafe lock.unlock()
    }

    internal func send(completion: Subscribers.Completion<Never>) {
        completionSentToPublished()
    }

    private func disassociate(_ conduit: ConduitBase<Output, Failure>) {
        unsafe lock.lock()
        downstreams.remove(conduit)
        unsafe lock.unlock()
    }
}

private func completionSentToPublished(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("unreachable", file: file, line: line)
}
