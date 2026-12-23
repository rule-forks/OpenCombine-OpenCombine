#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func multicast<SubjectType: Subject>(
        _ createSubject: @escaping () -> SubjectType
    ) -> Publishers.Multicast<Self, SubjectType>
    where Failure == SubjectType.Failure, Output == SubjectType.Output {
        return Publishers.Multicast(upstream: self, createSubject: createSubject)
    }

    public func multicast<SubjectType: Subject>(
        subject: SubjectType
    ) -> Publishers.Multicast<Self, SubjectType>
    where Failure == SubjectType.Failure, Output == SubjectType.Output {
        return multicast { subject }
    }
}

extension Publishers {

    @safe
    public final class Multicast<Upstream: Publisher, SubjectType: Subject>: ConnectablePublisher
    where
        Upstream.Failure == SubjectType.Failure,
        Upstream.Output == SubjectType.Output
    {
        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let createSubject: () -> SubjectType

        private let lock = unsafe UnfairLock.allocate()

        private var subject: SubjectType?

        private var lazySubject: SubjectType {
            unsafe lock.lock()
            if let subject {
                unsafe lock.unlock()
                return subject
            }

            let subject = createSubject()
            self.subject = subject
            unsafe lock.unlock()
            return subject
        }

        public init(upstream: Upstream, createSubject: @escaping () -> SubjectType) {
            self.upstream = upstream
            self.createSubject = createSubject
        }

        deinit {
            unsafe lock.deallocate()
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            SubjectType.Failure == Downstream.Failure,
            SubjectType.Output == Downstream.Input
        {
            lazySubject.subscribe(Inner(parent: self, downstream: subscriber))
        }

        public func connect() -> any Cancellable {
            return upstream.subscribe(lazySubject)
        }
    }
}

extension Publishers.Multicast {

    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Upstream.Output == Downstream.Input, Upstream.Failure == Downstream.Failure {

        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private enum State {
            case ready(upstream: Upstream, downstream: Downstream)
            case subscribed(
                upstream: Upstream,
                downstream: Downstream,
                subjectSubscription: any Subscription
            )
            case terminal
        }

        private let lock = unsafe UnfairLock.allocate()

        private var state: State

        fileprivate init(
            parent: Publishers.Multicast<Upstream, SubjectType>,
            downstream: Downstream
        ) {
            state = .ready(upstream: parent.upstream, downstream: downstream)
        }

        deinit {
            unsafe lock.deallocate()
        }

        fileprivate var description: String { return "Multicast" }

        fileprivate var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        fileprivate var playgroundDescription: Any { return description }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .ready(let upstream, let downstream) = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .subscribed(
                upstream: upstream,
                downstream: downstream,
                subjectSubscription: subscription
            )
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed(_, let downstream, let subjectSubscription) = state else {
                unsafe lock.unlock()
                return .none
            }
            unsafe lock.unlock()
            let newDemand = downstream.receive(input)
            if newDemand > 0 {
                subjectSubscription.request(newDemand)
            }
            return .none
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .subscribed(_, let downstream, _) = state else {
                unsafe lock.unlock()
                return
            }
            state = .terminal
            unsafe lock.unlock()
            downstream.receive(completion: completion)
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            guard case .subscribed(_, _, let subjectSubscription) = state else {
                unsafe lock.unlock()
                return
            }
            unsafe lock.unlock()
            subjectSubscription.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            guard case .subscribed(_, _, let subjectSubscription) = state else {
                unsafe lock.unlock()
                return
            }
            state = .terminal
            unsafe lock.unlock()
            subjectSubscription.cancel()
        }
    }
}
