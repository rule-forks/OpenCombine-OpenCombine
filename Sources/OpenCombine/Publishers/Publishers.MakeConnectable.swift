extension Publisher where Failure == Never {

    public func makeConnectable() -> Publishers.MakeConnectable<Self> {
        return .init(upstream: self)
    }
}

extension Publishers {

    public struct MakeConnectable<Upstream: Publisher>: ConnectablePublisher {
        private let inner: Multicast<Upstream, PassthroughSubject<Output, Failure>>

        public init(upstream: Upstream) {
            inner = upstream.multicast(subject: .init())
        }
    }
}

extension Publishers.MakeConnectable {
    public typealias Output = Upstream.Output

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Failure == Failure, Downstream.Input == Output {
        inner.subscribe(subscriber)
    }

    public func connect() -> any Cancellable {
        return inner.connect()
    }
}
