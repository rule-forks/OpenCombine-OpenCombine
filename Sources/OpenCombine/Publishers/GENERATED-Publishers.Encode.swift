#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

extension Publisher {

    public func encode<Coder: TopLevelEncoder>(
        encoder: Coder
    ) -> Publishers.Encode<Self, Coder> {
        return .init(upstream: self, encoder: encoder)
    }

    public func decode<Item: Decodable, Coder: TopLevelDecoder>(
        type: Item.Type,
        decoder: Coder
    ) -> Publishers.Decode<Self, Item, Coder> where Output == Coder.Input {
        return .init(upstream: self, decoder: decoder)
    }
}

extension Publishers {

    public struct Encode<Upstream: Publisher, Coder: TopLevelEncoder>: Publisher
    where Upstream.Output: Encodable {
        public typealias Failure = Error

        public typealias Output = Coder.Output

        public let upstream: Upstream

        private let _encode: (Upstream.Output) throws -> Output

        public init(upstream: Upstream, encoder: Coder) {
            self.upstream = upstream
            self._encode = encoder.encode
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where any Failure == Downstream.Failure, Output == Downstream.Input {
            upstream.subscribe(Inner(downstream: subscriber, encode: _encode))
        }
    }

    public struct Decode<Upstream: Publisher, Output: Decodable, Coder: TopLevelDecoder>: Publisher
    where Upstream.Output == Coder.Input {
        public typealias Failure = Error

        public let upstream: Upstream

        private let _decode: (Upstream.Output) throws -> Output

        public init(upstream: Upstream, decoder: Coder) {
            self.upstream = upstream
            self._decode = { try decoder.decode(Output.self, from: $0) }
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where any Failure == Downstream.Failure, Output == Downstream.Input {
            upstream.subscribe(Inner(downstream: subscriber, decode: _decode))
        }
    }
}

extension Publishers.Encode {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Output, Downstream.Failure == any Swift.Error {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream

        private let encode: (Upstream.Output) throws -> Output

        private let lock = unsafe UnfairLock.allocate()

        private var finished = false

        private var subscription: any Subscription?

        fileprivate init(
            downstream: Downstream,
            encode: @escaping (Upstream.Output) throws -> Output
        ) {
            self.downstream = downstream
            self.encode = encode
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            if finished || self.subscription != nil {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            self.subscription = subscription
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            if finished {
                unsafe lock.unlock()
                return .none
            }
            unsafe lock.unlock()
            do {
                return try downstream.receive(encode(input))
            } catch {
                unsafe lock.lock()
                finished = true
                let subscription = self.subscription.take()
                unsafe lock.unlock()
                subscription?.cancel()
                downstream.receive(completion: .failure(error))
                return .none
            }
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            if finished {
                unsafe lock.unlock()
                return
            }
            finished = true
            subscription = nil
            unsafe lock.unlock()
            downstream.receive(completion: completion.eraseError())
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            let subscription = self.subscription
            unsafe lock.unlock()
            subscription?.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            guard !finished, let subscription = self.subscription.take() else {
                unsafe lock.unlock()
                return
            }
            finished = true
            unsafe lock.unlock()
            subscription.cancel()
        }

        var description: String { return "Encode" }

        var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("finished", finished),
                ("upstreamSubscription", subscription as Any),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}

extension Publishers.Decode {
    @safe
    private final class Inner<Downstream: Subscriber>: Subscriber,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Output, Downstream.Failure == any Swift.Error {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream

        private let decode: (Upstream.Output) throws -> Output

        private let lock = unsafe UnfairLock.allocate()

        private var finished = false

        private var subscription: any Subscription?

        fileprivate init(
            downstream: Downstream,
            decode: @escaping (Upstream.Output) throws -> Output
        ) {
            self.downstream = downstream
            self.decode = decode
        }

        deinit {
            unsafe lock.deallocate()
        }

        func receive(subscription: any Subscription) {
            unsafe lock.lock()
            if finished || self.subscription != nil {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            self.subscription = subscription
            unsafe lock.unlock()
            downstream.receive(subscription: self)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            if finished {
                unsafe lock.unlock()
                return .none
            }
            unsafe lock.unlock()
            do {
                return try downstream.receive(decode(input))
            } catch {
                unsafe lock.lock()
                finished = true
                let subscription = self.subscription.take()
                unsafe lock.unlock()
                subscription?.cancel()
                downstream.receive(completion: .failure(error))
                return .none
            }
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            unsafe lock.lock()
            if finished {
                unsafe lock.unlock()
                return
            }
            finished = true
            subscription = nil
            unsafe lock.unlock()
            downstream.receive(completion: completion.eraseError())
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            let subscription = self.subscription
            unsafe lock.unlock()
            subscription?.request(demand)
        }

        func cancel() {
            unsafe lock.lock()
            guard !finished, let subscription = self.subscription.take() else {
                unsafe lock.unlock()
                return
            }
            finished = true
            unsafe lock.unlock()
            subscription.cancel()
        }

        var description: String { return "Decode" }

        var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("downstream", downstream),
                ("finished", finished),
                ("upstreamSubscription", subscription as Any),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}
