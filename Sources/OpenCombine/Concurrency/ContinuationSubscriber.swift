#if canImport(_Concurrency) && compiler(>=5.5)
    import _Concurrency
#endif
#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

#if canImport(_Concurrency) && compiler(>=5.5) || compiler(>=5.5.1)
    extension Future where Failure == Never {

        @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
        public var value: Output {
            get async {
                await ContinuationSubscriber.withUnsafeSubscription(self)
            }
        }
    }

    extension Future {

        @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
        public var value: Output {
            get async throws {
                try await ContinuationSubscriber.withUnsafeThrowingSubscription(self)
            }
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    @safe
    private final class ContinuationSubscriber<
        Input,
        UpstreamFailure: Swift.Error,
        ErrorOrNever: Swift.Error
    >: Subscriber {

        private var continuation: UnsafeContinuation<Input, ErrorOrNever>?
        private var subscription: any Subscription?
        private let lock = unsafe UnfairLock.allocate()

        private init(_ continuation: UnsafeContinuation<Input, ErrorOrNever>) {
            unsafe self.continuation = unsafe continuation
        }

        deinit {
            unsafe lock.deallocate()
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension ContinuationSubscriber where ErrorOrNever == any Swift.Error {
        fileprivate static func withUnsafeThrowingSubscription<Upstream: Publisher>(
            _ upstream: Upstream
        ) async throws -> Input
        where
            Upstream.Output == Input,
            Upstream.Failure == UpstreamFailure
        {
            unsafe try await withUnsafeThrowingContinuation { continuation in
                unsafe upstream.subscribe(ContinuationSubscriber(continuation))
            }
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension ContinuationSubscriber where UpstreamFailure == Never, ErrorOrNever == Never {
        fileprivate static func withUnsafeSubscription<Upstream: Publisher>(
            _ upstream: Upstream
        ) async -> Input
        where
            Upstream.Output == Input,
            Upstream.Failure == Never
        {
            unsafe await withUnsafeContinuation { continuation in
                unsafe upstream.subscribe(ContinuationSubscriber(continuation))
            }
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension ContinuationSubscriber {
        typealias Failure = UpstreamFailure

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard self.subscription == nil else {
                assertionFailure("Unexpected state: received subscription twice")
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            self.subscription = subscription
            unsafe lock.unlock()
            subscription.request(.max(1))
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            if let continuation = unsafe self.continuation.take() {
                unsafe lock.unlock()
                unsafe continuation.resume(returning: Transfer(value: input).value)
            } else {
                assertionFailure("Unexpected state: already completed")
                unsafe lock.unlock()
            }
            return .none
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            subscription = nil
            unsafe lock.unlock()
            completion.failure.map(handleFailure)
        }

        private func handleFailure(_ error: Failure) {
            unsafe lock.lock()
            if let continuation = unsafe self.continuation.take() {
                unsafe lock.unlock()
                guard let error = error as? ErrorOrNever else {
                    preconditionFailure("Failure is not ErrorOrNever")
                }
                unsafe continuation.resume(throwing: error)
            } else {
                assertionFailure("Unexpected state: already completed")
                unsafe lock.unlock()
            }
        }
    }

#endif
