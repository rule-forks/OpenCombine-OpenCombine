#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

@safe
public final class ObservableObjectPublisher: Publisher {

    private let lock = unsafe UnfairLock.allocate()

    private var connections = Set<Conduit>()

    private var identifier: ObjectIdentifier?

    public init() {}

    deinit {
        unsafe lock.deallocate()
    }
}

extension ObservableObjectPublisher {
    fileprivate class Conduit: Hashable {
        fileprivate func send() {
            abstractMethod()
        }
    }

    @safe
    fileprivate final class Inner<Downstream: Subscriber>: Conduit,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Void, Downstream.Failure == Never {
        private weak var parent: ObservableObjectPublisher?
        private let downstream: Downstream
        private let downstreamLock = unsafe UnfairRecursiveLock.allocate()
        private let lock = unsafe UnfairLock.allocate()
        private var state = State.initialized

        init(downstream: Downstream, parent: ObservableObjectPublisher) {
            self.parent = parent
            self.downstream = downstream
        }

        deinit {
            unsafe downstreamLock.deallocate()
            unsafe lock.deallocate()
        }

        override func send() {
            unsafe lock.lock()
            let state = self.state
            unsafe lock.unlock()
            if state == .active {
                unsafe downstreamLock.lock()
                _ = downstream.receive()
                unsafe downstreamLock.unlock()
            }
        }
    }
}

extension ObservableObjectPublisher.Conduit {
    static func == (lhs: ObservableObjectPublisher.Conduit, rhs: ObservableObjectPublisher.Conduit) -> Bool {
        return lhs === rhs
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

extension ObservableObjectPublisher.Inner {
    func request(_ demand: Subscribers.Demand) {
        unsafe lock.lock()
        if state == .initialized {
            state = .active
        }
        unsafe lock.unlock()
    }

    func cancel() {
        unsafe lock.lock()
        state = .terminal
        unsafe lock.unlock()
        parent?.remove(self)
    }

    var description: String { return "ObservableObjectPublisher" }

    var customMirror: Mirror {
        let children = CollectionOfOne<Mirror.Child>(("downstream", downstream))
        return Mirror(self, children: children)
    }

    var playgroundDescription: Any {
        return description
    }
}

extension ObservableObjectPublisher.Inner {
    private enum State {
        case initialized
        case active
        case terminal
    }
}

extension ObservableObjectPublisher {

    public typealias Output = Void

    public typealias Failure = Never

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Input == Void, Downstream.Failure == Never {
        let inner = Inner(downstream: subscriber, parent: self)
        unsafe lock.lock()
        connections.insert(inner)
        unsafe lock.unlock()
        subscriber.receive(subscription: inner)
    }

    public func send() {
        unsafe lock.lock()
        let connections = self.connections
        unsafe lock.unlock()
        for connection in connections {
            connection.send()
        }
    }

    private func remove(_ conduit: Conduit) {
        unsafe lock.lock()
        connections.remove(conduit)
        unsafe lock.unlock()
    }
}
