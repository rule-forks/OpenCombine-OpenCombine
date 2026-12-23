#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public struct TryScan<Upstream: Publisher, Output>: Publisher {

        public typealias Failure = Swift.Error

        public let upstream: Upstream

        public let initialResult: Output

        public let nextPartialResult: (Output, Upstream.Output) throws -> Output

        public init(
            upstream: Upstream,
            initialResult: Output,
            nextPartialResult: @escaping (Output, Upstream.Output) throws -> Output
        ) {
            self.upstream = upstream
            self.initialResult = initialResult
            self.nextPartialResult = nextPartialResult
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Output == Downstream.Input, Downstream.Failure == any Swift.Error {
            upstream.subscribe(
                Inner(
                    downstream: subscriber,
                    initialResult: initialResult,
                    nextPartialResult: nextPartialResult
                )
            )
        }
    }
}

extension Publishers.TryScan {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Failure == any Swift.Error {

        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream

        private let nextPartialResult: (Downstream.Input, Input) throws -> Downstream.Input

        private var result: Downstream.Input

        private var status = SubscriptionStatus.awaitingSubscription

        private let lock = unsafe UnfairLock.allocate()

        private var finished = false

        fileprivate init(
            downstream: Downstream,
            initialResult: Downstream.Input,
            nextPartialResult:
                @escaping (Downstream.Input, Input) throws -> Downstream.Input
        ) {
            self.downstream = downstream
            self.nextPartialResult = nextPartialResult
            self.result = initialResult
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

        func receive(_ input: Input) -> Subscribers.Demand {
            do throws(any Swift.Error) {
                result = try nextPartialResult(result, input)
                return downstream.receive(result)
            } catch {
                unsafe lock.lock()
                guard case .subscribed(let subscription) = status else {
                    unsafe lock.unlock()
                    return .none
                }
                status = .terminal
                unsafe lock.unlock()
                subscription.cancel()
                downstream.receive(completion: .failure(error))
                return .none
            }
        }

        func receive(completion: Subscribers.Completion<Upstream.Failure>) {
            guard case .subscribed = status else {
                return
            }
            downstream.receive(completion: completion.eraseError())
        }

        func request(_ demand: Subscribers.Demand) {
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
            unsafe lock.unlock()
            subscription.cancel()
        }

        var description: String { return "TryScan" }

        var customMirror: Mirror {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("status", status),
                ("result", result),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}
