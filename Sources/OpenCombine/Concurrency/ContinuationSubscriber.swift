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
        UpstreamFailure: Swift.Error
    >: Subscriber {

        private var continuation: UnsafeContinuation<Result<Input, UpstreamFailure>, Never>?
        private var subscription: any Subscription?
        private let lock = unsafe UnfairLock.allocate()

        private init(_ continuation: UnsafeContinuation<Result<Input, UpstreamFailure>, Never>) {
            unsafe self.continuation = unsafe continuation
        }

        deinit {
            unsafe lock.deallocate()
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension ContinuationSubscriber {
        fileprivate static func withUnsafeThrowingSubscription<Upstream: Publisher>(
            _ upstream: Upstream
        ) async throws(UpstreamFailure) -> Input
        where
            Upstream.Output == Input,
            Upstream.Failure == UpstreamFailure
        {
            let result = unsafe await withUnsafeContinuation { continuation in
                unsafe upstream.subscribe(ContinuationSubscriber(continuation))
            }
            return try result.get()
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension ContinuationSubscriber where UpstreamFailure == Never {
        fileprivate static func withUnsafeSubscription<Upstream: Publisher>(
            _ upstream: Upstream
        ) async -> Input
        where
            Upstream.Output == Input,
            Upstream.Failure == Never
        {
            let result = unsafe await withUnsafeContinuation { continuation in
                unsafe upstream.subscribe(ContinuationSubscriber(continuation))
            }
            return result.success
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
                unsafe continuation.resume(returning: .success(Transfer(value: input).value))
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
                unsafe continuation.resume(returning: .failure(error))
            } else {
                assertionFailure("Unexpected state: already completed")
                unsafe lock.unlock()
            }
        }
    }

#endif
