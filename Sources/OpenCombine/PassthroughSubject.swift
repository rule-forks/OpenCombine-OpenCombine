#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

@safe
public final class PassthroughSubject<Output, Failure: Swift.Error>: Subject {

    private let lock = unsafe UnfairLock.allocate()

    private var active = true

    private var completion: Subscribers.Completion<Failure>?

    private var downstreams = ConduitList<Output, Failure>.empty

    internal var upstreamSubscriptions: [any Subscription] = []

    internal var hasAnyDownstreamDemand = false

    public init() {}

    deinit {
        for subscription in upstreamSubscriptions {
            subscription.cancel()
        }
        unsafe lock.deallocate()
    }
}

extension PassthroughSubject {

    @safe
    fileprivate final class Conduit<Downstream: Subscriber>: ConduitBase<Output, Failure>,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Output, Downstream.Failure == Failure {
        fileprivate var parent: PassthroughSubject?

        fileprivate var downstream: Downstream?

        fileprivate var demand = Subscribers.Demand.none

        private var lock = unsafe UnfairLock.allocate()

        private var downstreamLock = unsafe UnfairRecursiveLock.allocate()

        fileprivate init(
            parent: PassthroughSubject,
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
                unsafe lock.unlock()
                return
            }
            demand -= 1
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            let newDemand = downstream.receive(output)
            unsafe downstreamLock.unlock()
            guard newDemand > 0 else { return }
            unsafe lock.lock()
            demand += newDemand
            unsafe lock.unlock()
        }

        override func finish(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard let downstream = self.downstream.take() else {
                unsafe lock.unlock()
                return
            }
            let parent = self.parent.take()
            unsafe lock.unlock()
            parent?.disassociate(self)
            unsafe downstreamLock.lock()
            downstream.receive(completion: completion)
            unsafe downstreamLock.unlock()
        }

        override func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            if self.downstream == nil {
                unsafe lock.unlock()
                return
            }
            self.demand += demand
            let parent = self.parent
            unsafe lock.unlock()
            parent?.acknowledgeDownstreamDemand()
        }

        override func cancel() {
            unsafe lock.lock()
            if downstream.take() == nil {
                unsafe lock.unlock()
                return
            }
            let parent = self.parent.take()
            unsafe lock.unlock()
            parent?.disassociate(self)
        }
    }
}

extension PassthroughSubject.Conduit {
    fileprivate var description: String { return "PassthroughSubject" }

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

extension PassthroughSubject {

    public func send(subscription: any Subscription) {
        unsafe lock.lock()
        upstreamSubscriptions.append(subscription)
        let hasAnyDownstreamDemand = self.hasAnyDownstreamDemand
        unsafe lock.unlock()
        if hasAnyDownstreamDemand {
            subscription.request(.unlimited)
        }
    }

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Output == Downstream.Input, Failure == Downstream.Failure {
        unsafe lock.lock()
        if active {
            let conduit = Conduit(parent: self, downstream: subscriber)
            downstreams.insert(conduit)
            unsafe lock.unlock()
            subscriber.receive(subscription: conduit)
        } else {
            guard let completion = self.completion else {
                preconditionFailure("A subject without downstreams has completed")
            }
            unsafe lock.unlock()
            subscriber.receive(subscription: Subscriptions.empty)
            subscriber.receive(completion: completion)
        }
    }

    public func send(_ input: Output) {
        unsafe lock.lock()
        guard active else {
            unsafe lock.unlock()
            return
        }
        let downstreams = self.downstreams
        unsafe lock.unlock()
        downstreams.forEach { conduit in
            conduit.offer(input)
        }
    }

    public func send(completion: Subscribers.Completion<Failure>) {
        unsafe lock.lock()
        guard active else {
            unsafe lock.unlock()
            return
        }
        active = false
        self.completion = completion
        let downstreams = self.downstreams.take()
        unsafe lock.unlock()
        downstreams.forEach { conduit in
            conduit.finish(completion: completion)
        }
    }

    private func acknowledgeDownstreamDemand() {
        unsafe lock.lock()
        if hasAnyDownstreamDemand {
            unsafe lock.unlock()
            return
        }
        hasAnyDownstreamDemand = true
        let upstreamSubscriptions = self.upstreamSubscriptions
        unsafe lock.unlock()
        for subscription in upstreamSubscriptions {
            subscription.request(.unlimited)
        }
    }

    private func disassociate(_ conduit: ConduitBase<Output, Failure>) {
        unsafe lock.lock()
        guard active else {
            unsafe lock.unlock()
            return
        }
        downstreams.remove(conduit)
        unsafe lock.unlock()
    }
}
