#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension ConnectablePublisher {

    public func autoconnect() -> Publishers.Autoconnect<Self> {
        return .init(upstream: self)
    }
}

extension Publishers {

    @safe
    public class Autoconnect<Upstream: ConnectablePublisher>: Publisher {

        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        private enum State {
            case disconnected
            case connected(refcount: Int, connection: any Cancellable)
        }

        public final let upstream: Upstream

        private let lock = unsafe UnfairLock.allocate()

        private var state = State.disconnected

        public init(upstream: Upstream) {
            self.upstream = upstream
        }

        deinit {
            unsafe lock.deallocate()
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Output, Downstream.Failure == Failure {
            let inner = Inner(parent: self, downstream: subscriber)
            unsafe lock.lock()
            switch state {
            case .connected(let refcount, let connection):
                state = .connected(refcount: refcount + 1, connection: connection)
                unsafe lock.unlock()
                upstream.subscribe(inner)

            case .disconnected:
                unsafe lock.unlock()
                upstream.subscribe(inner)
                let connection = upstream.connect()
                unsafe lock.lock()
                state = .connected(refcount: 1, connection: connection)
                unsafe lock.unlock()
            }
        }

        fileprivate func willCancel() {
            unsafe lock.lock()
            switch state {
            case .connected(let refcount, let connection):
                if refcount <= 1 {
                    self.state = .disconnected
                    unsafe lock.unlock()
                    connection.cancel()
                } else {
                    state = .connected(refcount: refcount - 1, connection: connection)
                    unsafe lock.unlock()
                }

            case .disconnected:
                unsafe lock.unlock()
            }
        }
    }
}

extension Publishers.Autoconnect {

    private struct Inner<Downstream: Subscriber>: Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Output, Downstream.Failure == Failure {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        fileprivate let combineIdentifier = CombineIdentifier()

        private let parent: Publishers.Autoconnect<Upstream>

        private let downstream: Downstream

        fileprivate init(
            parent: Publishers.Autoconnect<Upstream>,
            downstream: Downstream
        ) {
            self.parent = parent
            self.downstream = downstream
        }

        fileprivate func receive(subscription: any Subscription) {
            let sideEffectSubscription = SideEffectSubscription(
                subscription,
                parent: parent
            )
            downstream.receive(subscription: sideEffectSubscription)
        }

        fileprivate func receive(_ input: Upstream.Output) -> Subscribers.Demand {
            return downstream.receive(input)
        }

        fileprivate func receive(completion: Subscribers.Completion<Failure>) {
            downstream.receive(completion: completion)
        }

        fileprivate var description: String { return "Autoconnect" }

        fileprivate var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("parent", parent),
                ("downstream", downstream),
            ]
            return Mirror(self, children: children)
        }

        fileprivate var playgroundDescription: Any { return description }
    }

    private struct SideEffectSubscription: Subscription,
        CustomStringConvertible,
        CustomPlaygroundDisplayConvertible
    {
        private let parent: Publishers.Autoconnect<Upstream>

        private let upstreamSubscription: any Subscription

        fileprivate init(
            _ upstreamSubscription: some Subscription,
            parent: Publishers.Autoconnect<Upstream>
        ) {
            self.parent = parent
            self.upstreamSubscription = upstreamSubscription
        }

        fileprivate func request(_ demand: Subscribers.Demand) {
            upstreamSubscription.request(demand)
        }

        fileprivate func cancel() {
            parent.willCancel()
            upstreamSubscription.cancel()
        }

        fileprivate var combineIdentifier: CombineIdentifier {
            return upstreamSubscription.combineIdentifier
        }

        fileprivate var description: String {
            return String(describing: upstreamSubscription)
        }

        var playgroundDescription: Any {
            return description
        }
    }
}
