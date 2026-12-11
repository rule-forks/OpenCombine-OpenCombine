#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

extension Publisher {

    public func `catch`<NewPublisher: Publisher>(
        _ handler: @escaping (Failure) -> NewPublisher
    ) -> Publishers.Catch<Self, NewPublisher>
    where NewPublisher.Output == Output {
        return .init(upstream: self, handler: handler)
    }

    public func tryCatch<NewPublisher: Publisher>(
        _ handler: @escaping (Failure) throws -> NewPublisher
    ) -> Publishers.TryCatch<Self, NewPublisher>
    where NewPublisher.Output == Output {
        return .init(upstream: self, handler: handler)
    }
}

extension Publishers {

    public struct Catch<Upstream: Publisher, NewPublisher: Publisher>: Publisher
    where Upstream.Output == NewPublisher.Output {
        public typealias Output = Upstream.Output

        public typealias Failure = NewPublisher.Failure

        public let upstream: Upstream

        public let handler: (Upstream.Failure) -> NewPublisher

        public init(
            upstream: Upstream,
            handler: @escaping (Upstream.Failure) -> NewPublisher
        ) {
            self.upstream = upstream
            self.handler = handler
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Output, Downstream.Failure == Failure {
            let inner = Inner(downstream: subscriber, handler: handler)
            let uncaughtS = Inner.UncaughtS(inner: inner)
            upstream.subscribe(uncaughtS)
        }
    }

    public struct TryCatch<Upstream: Publisher, NewPublisher: Publisher>: Publisher
    where Upstream.Output == NewPublisher.Output {
        public typealias Output = Upstream.Output

        public typealias Failure = Error

        public let upstream: Upstream

        public let handler: (Upstream.Failure) throws -> NewPublisher

        public init(
            upstream: Upstream,
            handler: @escaping (Upstream.Failure) throws -> NewPublisher
        ) {
            self.upstream = upstream
            self.handler = handler
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Output, Downstream.Failure == any Failure {
            let inner = Inner(downstream: subscriber, handler: handler)
            let uncaughtS = Inner.UncaughtS(inner: inner)
            upstream.subscribe(uncaughtS)
        }
    }
}

extension Publishers.Catch {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Downstream.Input == Upstream.Output,
        Downstream.Failure == NewPublisher.Failure
    {
        struct UncaughtS: Subscriber,
            CustomStringConvertible,
            CustomReflectable,
            CustomPlaygroundDisplayConvertible
        {
            typealias Input = Upstream.Output

            typealias Failure = Upstream.Failure

            let inner: Inner

            var combineIdentifier: CombineIdentifier { return inner.combineIdentifier }

            func receive(subscription: any Subscription) {
                inner.receivePre(subscription: subscription)
            }

            func receive(_ input: Input) -> Subscribers.Demand {
                return inner.receivePre(input)
            }

            func receive(completion: Subscribers.Completion<Failure>) {
                return inner.receivePre(completion: completion)
            }

            var description: String { return inner.description }

            var customMirror: Mirror { return inner.customMirror }

            var playgroundDescription: Any { return description }
        }

        struct CaughtS: Subscriber,
            CustomStringConvertible,
            CustomReflectable,
            CustomPlaygroundDisplayConvertible
        {
            typealias Input = NewPublisher.Output

            typealias Failure = NewPublisher.Failure

            let inner: Inner

            var combineIdentifier: CombineIdentifier { return inner.combineIdentifier }

            func receive(subscription: any Subscription) {
                inner.receivePost(subscription: subscription)
            }

            func receive(_ input: Input) -> Subscribers.Demand {
                return inner.receivePost(input)
            }

            func receive(completion: Subscribers.Completion<Failure>) {
                inner.receivePost(completion: completion)
            }

            var description: String { return inner.description }

            var customMirror: Mirror { return inner.customMirror }

            var playgroundDescription: Any { return description }
        }

        private enum State {
            case pendingPre
            case pre(any Subscription)
            case pendingPost
            case post(any Subscription)
            case cancelled
        }

        private let lock = unsafe UnfairLock.allocate()

        private var demand = Subscribers.Demand.none

        private var state = State.pendingPre

        private let downstream: Downstream

        private let handler: (Upstream.Failure) -> NewPublisher

        init(
            downstream: Downstream,
            handler: @escaping (Upstream.Failure) -> NewPublisher
        ) {
            self.downstream = downstream
            self.handler = handler
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receivePre(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .pendingPre = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .pre(subscription)
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receivePre(_ input: Upstream.Output) -> Subscribers.Demand {
            unsafe lock.lock()
            demand -= 1
            unsafe lock.unlock()
            let newDemand = downstream.receive(input)
            unsafe lock.lock()
            demand += newDemand
            unsafe lock.unlock()
            return newDemand
        }

        func receivePre(completion: Subscribers.Completion<Upstream.Failure>) {
            switch completion {
            case .finished:
                unsafe lock.lock()
                switch state {
                case .pre:
                    state = .cancelled
                    unsafe lock.unlock()
                    downstream.receive(completion: .finished)

                case .pendingPre, .pendingPost, .post, .cancelled:
                    unsafe lock.unlock()
                }

            case .failure(let error):
                unsafe lock.lock()
                switch state {
                case .pre:
                    state = .pendingPost
                    unsafe lock.unlock()
                    handler(error).subscribe(CaughtS(inner: self))

                case .cancelled:
                    unsafe lock.unlock()

                case .pendingPre, .post, .pendingPost:
                    completionBeforeSubscription()
                }
            }
        }

        func receivePost(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .pendingPost = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .post(subscription)
            let demand = self.demand
            unsafe lock.unlock()
            if demand > 0 {
                subscription.request(demand)
            }
        }

        func receivePost(_ input: NewPublisher.Output) -> Subscribers.Demand {
            return downstream.receive(input)
        }

        func receivePost(completion: Subscribers.Completion<NewPublisher.Failure>) {
            unsafe lock.lock()
            guard case .post = state else {
                unsafe lock.unlock()
                return
            }
            state = .cancelled
            unsafe lock.unlock()
            downstream.receive(completion: completion)
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            switch state {
            case .pendingPre:
                requestBeforeSubscription()

            case .pre(let subscription):
                self.demand += demand
                unsafe lock.unlock()
                subscription.request(demand)

            case .pendingPost:
                self.demand += demand
                unsafe lock.unlock()

            case .post(let subscription):
                unsafe lock.unlock()
                subscription.request(demand)

            case .cancelled:
                unsafe lock.unlock()
            }
        }

        func cancel() {
            unsafe lock.lock()
            switch state {
            case .pre(let subscription), .post(let subscription):
                state = .cancelled
                unsafe lock.unlock()
                subscription.cancel()

            case .pendingPre, .pendingPost, .cancelled:
                unsafe lock.unlock()
            }
        }

        var description: String { return "Catch" }

        var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("demand", demand),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}

extension Publishers.TryCatch {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where
        Downstream.Input == Upstream.Output,
        Downstream.Failure == any Swift.Error
    {
        struct UncaughtS: Subscriber,
            CustomStringConvertible,
            CustomReflectable,
            CustomPlaygroundDisplayConvertible
        {
            typealias Input = Upstream.Output

            typealias Failure = Upstream.Failure

            let inner: Inner

            var combineIdentifier: CombineIdentifier { return inner.combineIdentifier }

            func receive(subscription: any Subscription) {
                inner.receivePre(subscription: subscription)
            }

            func receive(_ input: Input) -> Subscribers.Demand {
                return inner.receivePre(input)
            }

            func receive(completion: Subscribers.Completion<Failure>) {
                return inner.receivePre(completion: completion)
            }

            var description: String { return inner.description }

            var customMirror: Mirror { return inner.customMirror }

            var playgroundDescription: Any { return description }
        }

        struct CaughtS: Subscriber,
            CustomStringConvertible,
            CustomReflectable,
            CustomPlaygroundDisplayConvertible
        {
            typealias Input = NewPublisher.Output

            typealias Failure = NewPublisher.Failure

            let inner: Inner

            var combineIdentifier: CombineIdentifier { return inner.combineIdentifier }

            func receive(subscription: any Subscription) {
                inner.receivePost(subscription: subscription)
            }

            func receive(_ input: Input) -> Subscribers.Demand {
                return inner.receivePost(input)
            }

            func receive(completion: Subscribers.Completion<Failure>) {
                inner.receivePost(completion: completion)
            }

            var description: String { return inner.description }

            var customMirror: Mirror { return inner.customMirror }

            var playgroundDescription: Any { return description }
        }

        private enum State {
            case pendingPre
            case pre(any Subscription)
            case pendingPost
            case post(any Subscription)
            case cancelled
        }

        private let lock = unsafe UnfairLock.allocate()

        private var demand = Subscribers.Demand.none

        private var state = State.pendingPre

        private let downstream: Downstream

        private let handler: (Upstream.Failure) throws -> NewPublisher

        init(
            downstream: Downstream,
            handler: @escaping (Upstream.Failure) throws -> NewPublisher
        ) {
            self.downstream = downstream
            self.handler = handler
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receivePre(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .pendingPre = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .pre(subscription)
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receivePre(_ input: Upstream.Output) -> Subscribers.Demand {
            unsafe lock.lock()
            demand -= 1
            unsafe lock.unlock()
            let newDemand = downstream.receive(input)
            unsafe lock.lock()
            demand += newDemand
            unsafe lock.unlock()
            return newDemand
        }

        func receivePre(completion: Subscribers.Completion<Upstream.Failure>) {
            switch completion {
            case .finished:
                unsafe lock.lock()
                switch state {
                case .pre:
                    state = .cancelled
                    unsafe lock.unlock()
                    downstream.receive(completion: .finished)

                case .pendingPre, .pendingPost, .post, .cancelled:
                    unsafe lock.unlock()
                }

            case .failure(let error):
                unsafe lock.lock()
                switch state {
                case .pre:
                    state = .pendingPost
                    unsafe lock.unlock()
                    do {
                        try handler(error).subscribe(CaughtS(inner: self))
                    } catch let anotherError {
                        unsafe lock.lock()
                        state = .cancelled
                        unsafe lock.unlock()
                        downstream.receive(completion: .failure(anotherError))
                    }

                case .cancelled:
                    unsafe lock.unlock()

                case .pendingPre, .post, .pendingPost:
                    completionBeforeSubscription()
                }
            }
        }

        func receivePost(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .pendingPost = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .post(subscription)
            let demand = self.demand
            unsafe lock.unlock()
            if demand > 0 {
                subscription.request(demand)
            }
        }

        func receivePost(_ input: NewPublisher.Output) -> Subscribers.Demand {
            return downstream.receive(input)
        }

        func receivePost(completion: Subscribers.Completion<NewPublisher.Failure>) {
            unsafe lock.lock()
            guard case .post = state else {
                unsafe lock.unlock()
                return
            }
            state = .cancelled
            unsafe lock.unlock()
            downstream.receive(completion: completion.eraseError())
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            switch state {
            case .pendingPre:
                requestBeforeSubscription()

            case .pre(let subscription):
                self.demand += demand
                unsafe lock.unlock()
                subscription.request(demand)

            case .pendingPost:
                self.demand += demand
                unsafe lock.unlock()

            case .post(let subscription):
                unsafe lock.unlock()
                subscription.request(demand)

            case .cancelled:
                unsafe lock.unlock()
            }
        }

        func cancel() {
            unsafe lock.lock()
            switch state {
            case .pre(let subscription), .post(let subscription):
                state = .cancelled
                unsafe lock.unlock()
                subscription.cancel()

            case .pendingPre, .pendingPost, .cancelled:
                unsafe lock.unlock()
            }
        }

        var description: String { return "TryCatch" }

        var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("demand", demand),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}

private func completionBeforeSubscription(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError(
        "Unexpected state: received completion but do not have subscription",
        file: file,
        line: line
    )
}

private func requestBeforeSubscription(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError(
        "Unexpected state: request before subscription sent",
        file: file,
        line: line
    )
}
