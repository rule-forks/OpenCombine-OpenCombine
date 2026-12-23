#if canImport(_Concurrency) && compiler(>=5.5)
    import _Concurrency
#endif
#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

#if canImport(_Concurrency) && compiler(>=5.5) || compiler(>=5.5.1)
    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncThrowingPublisher.Iterator {

        // SAFETY: `lock` guards `pending`, `state` and `pendingDemand`; no continuation is resumed under it.
        @safe
        final class Inner: Subscriber, Cancellable, @unchecked Sendable {
            private let lock = unsafe UnfairLock.allocate()
            private var pending: [UnsafeContinuation<Result<Input?, Failure>, Never>] = unsafe []
            private var state = State.awaitingSubscription
            private var pendingDemand = Subscribers.Demand.none

            deinit {
                unsafe lock.deallocate()
            }
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncThrowingPublisher.Iterator.Inner {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = state else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            state = .subscribed(subscription)
            let pendingDemand = self.pendingDemand
            self.pendingDemand = .none
            unsafe lock.unlock()
            if pendingDemand != .none {
                subscription.request(pendingDemand)
            }
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = state else {
                let pending = unsafe self.pending.take()
                unsafe lock.unlock()
                unsafe Self.finish(pending)
                return .none
            }
            unsafe precondition(!pending.isEmpty, "Received an output without requesting demand")
            let continuation = unsafe pending.removeFirst()
            unsafe lock.unlock()
            unsafe continuation.resume(returning: .success(Transfer(value: input).value))
            return .none
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            switch state {
            case .awaitingSubscription, .subscribed:
                if let continuation = unsafe pending.first {
                    state = .terminal(nil)
                    let remaining = unsafe pending.take().dropFirst()
                    unsafe lock.unlock()
                    switch completion {
                    case .finished:
                        unsafe continuation.resume(returning: .success(nil))

                    case .failure(let error):
                        unsafe continuation.resume(returning: .failure(error))
                    }
                    unsafe Self.finish(remaining)
                } else {
                    state = .terminal(completion.failure)
                    unsafe lock.unlock()
                }

            case .terminal:
                let pending = unsafe self.pending.take()
                unsafe lock.unlock()
                unsafe Self.finish(pending)
            }
        }

        func cancel() {
            unsafe lock.lock()
            let pending = unsafe self.pending.take()
            guard case .subscribed(let subscription) = state else {
                state = .terminal(nil)
                unsafe lock.unlock()
                unsafe Self.finish(pending)
                return
            }
            state = .terminal(nil)
            unsafe lock.unlock()
            subscription.cancel()
            unsafe Self.finish(pending)
        }

        func next() async throws(Failure) -> Input? {
            let result: Result<Input?, Failure> = unsafe await withUnsafeContinuation { continuation in
                unsafe lock.lock()
                switch state {
                case .awaitingSubscription:
                    unsafe pending.append(continuation)
                    pendingDemand += 1
                    unsafe lock.unlock()

                case .subscribed(let subscription):
                    unsafe pending.append(continuation)
                    unsafe lock.unlock()
                    subscription.request(.max(1))

                case .terminal(nil):
                    unsafe lock.unlock()
                    unsafe continuation.resume(returning: .success(nil))

                case .terminal(let error?):
                    state = .terminal(nil)
                    unsafe lock.unlock()
                    unsafe continuation.resume(returning: .failure(error))
                }
            }
            return try result.get()
        }

        private static func finish(
            _ continuations: some Swift.Sequence<UnsafeContinuation<Result<Input?, Failure>, Never>>
        ) {
            for unsafe continuation in continuations {
                unsafe continuation.resume(returning: .success(nil))
            }
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncThrowingPublisher.Iterator.Inner {
        private enum State {
            case awaitingSubscription
            case subscribed(any Subscription)
            case terminal(Failure?)
        }
    }
#endif
