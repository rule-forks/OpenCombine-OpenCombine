#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public struct TryDropWhile<Upstream: Publisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Swift.Error

        public let upstream: Upstream

        public let predicate: (Upstream.Output) throws -> Bool

        public init(upstream: Upstream, predicate: @escaping (Output) throws -> Bool) {
            self.upstream = upstream
            self.predicate = predicate
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Output == Downstream.Input, Downstream.Failure == any Swift.Error {
            upstream.subscribe(Inner(downstream: subscriber, predicate: predicate))
        }
    }
}

extension Publishers.TryDropWhile {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Upstream.Output == Downstream.Input, Downstream.Failure == any Swift.Error {

        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private var status = SubscriptionStatus.awaitingSubscription

        private let downstream: Downstream

        private var predicate: ((Input) throws -> Bool)?

        private var dropping = true

        private var finished = false

        private let lock = unsafe UnfairLock.allocate()

        fileprivate init(
            downstream: Downstream,
            predicate: @escaping (Input) throws -> Bool
        ) {
            self.downstream = downstream
            self.predicate = predicate
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = status else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            status = .subscribed(subscription)
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receive(_ input: Upstream.Output) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = status,
                let shouldDrop = predicate
            else {
                unsafe lock.unlock()
                return .none
            }
            let dropping = self.dropping
            unsafe lock.unlock()

            if dropping {
                do throws(any Swift.Error) {
                    if try shouldDrop(input) {
                        return .max(1)
                    } else {
                        unsafe lock.lock()
                        self.dropping = false
                        unsafe lock.unlock()
                    }
                } catch {
                    unsafe lock.lock()
                    status = .terminal
                    predicate = nil
                    finished = true
                    unsafe lock.unlock()
                    subscription.cancel()
                    downstream.receive(completion: .failure(error))
                    return .none
                }
            }

            return downstream.receive(input)
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            guard case .subscribed = status else {
                unsafe lock.unlock()
                return
            }
            status = .terminal
            let wasFinished = finished
            finished = true
            unsafe lock.unlock()

            if !wasFinished {
                downstream.receive(completion: completion.eraseError())
            }
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            guard case .subscribed(let subscription) = status else {
                unsafe lock.unlock()
                return
            }
            unsafe lock.unlock()
            subscription.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = status else {
                unsafe lock.unlock()
                return
            }
            status = .terminal
            predicate = nil
            finished = true
            unsafe lock.unlock()
            subscription.cancel()
        }

        var description: String { return "TryDropWhile" }

        var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

        var playgroundDescription: Any { return description }
    }
}
