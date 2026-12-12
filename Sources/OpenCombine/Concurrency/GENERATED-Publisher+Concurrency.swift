#if canImport(_Concurrency) && compiler(>=5.5)
    public import _Concurrency
#endif
#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

#if canImport(_Concurrency) && compiler(>=5.5) || compiler(>=5.5.1)
    extension Publisher where Failure == Never {

        @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
        public var values: AsyncPublisher<Self> {
            return .init(self)
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    public struct AsyncPublisher<Upstream: Publisher>: AsyncSequence
    where Upstream.Failure == Never {

        public typealias Element = Upstream.Output

        public struct Iterator: AsyncIteratorProtocol {

            public typealias Element = Upstream.Output

            fileprivate let inner: Inner

            @concurrent public mutating func next() async -> Element? {
                return await withTaskCancellationHandler(
                    operation: { [inner] in await inner.next() },
                    onCancel: { [inner] in inner.cancel() }
                )
            }
        }

        public typealias AsyncIterator = Iterator

        private let publisher: Upstream

        public init(_ publisher: Upstream) {
            self.publisher = publisher
        }

        public func makeAsyncIterator() -> Iterator {
            let inner = Iterator.Inner()
            publisher.subscribe(inner)
            return Iterator(inner: inner)
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncPublisher.Iterator {

        @safe
        fileprivate final class Inner: Subscriber, Cancellable {
            typealias Input = Upstream.Output
            typealias Failure = Upstream.Failure

            private enum State {
                case awaitingSubscription
                case subscribed(any Subscription)
                case terminal
            }

            private let lock = unsafe UnfairLock.allocate()
            private var pending: [UnsafeContinuation<Input?, Never>] = unsafe []
            private var state = State.awaitingSubscription
            private var pendingDemand = Subscribers.Demand.none

            deinit {
                unsafe lock.deallocate()
            }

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
                    unsafe pending.resumeAllWithNil()
                    return .none
                }
                unsafe precondition(!pending.isEmpty, "Received an output without requesting demand")
                let continuation = unsafe pending.removeFirst()
                unsafe lock.unlock()
                unsafe continuation.resume(returning: input)
                return .none
            }

            func receive(completion: Subscribers.Completion<Failure>) {
                unsafe lock.lock()
                state = .terminal
                let pending = unsafe self.pending.take()
                unsafe lock.unlock()
                unsafe pending.resumeAllWithNil()
            }

            func cancel() {
                unsafe lock.lock()
                let pending = unsafe self.pending.take()
                guard case .subscribed(let subscription) = state else {
                    state = .terminal
                    unsafe lock.unlock()
                    unsafe pending.resumeAllWithNil()
                    return
                }
                state = .terminal
                unsafe lock.unlock()
                subscription.cancel()
                unsafe pending.resumeAllWithNil()
            }

            fileprivate func next() async -> Input? {
                return unsafe await withUnsafeContinuation { continuation in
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

                    case .terminal:
                        unsafe lock.unlock()
                        unsafe continuation.resume(returning: nil)
                    }
                }
            }
        }
    }
    extension Publisher {

        @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
        public var values: AsyncThrowingPublisher<Self> {
            return .init(self)
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    public struct AsyncThrowingPublisher<Upstream: Publisher>: AsyncSequence {

        public typealias Element = Upstream.Output

        public struct Iterator: AsyncIteratorProtocol {

            public typealias Element = Upstream.Output

            fileprivate let inner: Inner

            @concurrent public mutating func next() async throws -> Element? {
                return try await withTaskCancellationHandler(
                    operation: { [inner] in try await inner.next() },
                    onCancel: { [inner] in inner.cancel() }
                )
            }
        }

        public typealias AsyncIterator = Iterator

        private let publisher: Upstream

        public init(_ publisher: Upstream) {
            self.publisher = publisher
        }

        public func makeAsyncIterator() -> Iterator {
            let inner = Iterator.Inner()
            publisher.subscribe(inner)
            return Iterator(inner: inner)
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension AsyncThrowingPublisher.Iterator {

        @safe
        fileprivate final class Inner: Subscriber, Cancellable {
            typealias Input = Upstream.Output
            typealias Failure = Upstream.Failure

            private enum State {
                case awaitingSubscription
                case subscribed(any Subscription)
                case terminal(any Swift.Error?)
            }

            private let lock = unsafe UnfairLock.allocate()
            private var pending: [UnsafeContinuation<Input?, any Swift.Error>] = unsafe []
            private var state = State.awaitingSubscription
            private var pendingDemand = Subscribers.Demand.none

            deinit {
                unsafe lock.deallocate()
            }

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
                    unsafe pending.resumeAllWithNil()
                    return .none
                }
                unsafe precondition(!pending.isEmpty, "Received an output without requesting demand")
                let continuation = unsafe pending.removeFirst()
                unsafe lock.unlock()
                unsafe continuation.resume(returning: input)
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
                            unsafe continuation.resume(returning: nil)

                        case .failure(let error):
                            unsafe continuation.resume(throwing: error)
                        }
                        unsafe remaining.resumeAllWithNil()
                    } else {
                        state = .terminal(completion.failure)
                        unsafe lock.unlock()
                    }

                case .terminal:
                    let pending = unsafe self.pending.take()
                    unsafe lock.unlock()
                    unsafe pending.resumeAllWithNil()
                }
            }

            func cancel() {
                unsafe lock.lock()
                let pending = unsafe self.pending.take()
                guard case .subscribed(let subscription) = state else {
                    state = .terminal(nil)
                    unsafe lock.unlock()
                    unsafe pending.resumeAllWithNil()
                    return
                }
                state = .terminal(nil)
                unsafe lock.unlock()
                subscription.cancel()
                unsafe pending.resumeAllWithNil()
            }

            fileprivate func next() async throws -> Input? {
                return unsafe try await withUnsafeThrowingContinuation { continuation in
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
                        unsafe continuation.resume(returning: nil)

                    case .terminal(let error?):
                        state = .terminal(nil)
                        unsafe lock.unlock()
                        unsafe continuation.resume(throwing: error)
                    }
                }
            }
        }
    }

    @available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
    extension Sequence {
        fileprivate func resumeAllWithNil<Output, Failure: Swift.Error>()
        where Element == UnsafeContinuation<Output?, Failure> {
            for unsafe continuation in self {
                unsafe continuation.resume(returning: nil)
            }
        }
    }
#endif
