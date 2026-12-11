#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

public protocol ObservableObject: AnyObject {

    associatedtype ObjectWillChangePublisher: Publisher = ObservableObjectPublisher
    where ObjectWillChangePublisher.Failure == Never

    var objectWillChange: ObjectWillChangePublisher { get }
}

private protocol _ObservableObjectProperty {
    var objectWillChange: ObservableObjectPublisher? { get nonmutating set }
}

#if swift(>=5.1)
    extension Published: _ObservableObjectProperty {}

    extension ObservableObject where ObjectWillChangePublisher == ObservableObjectPublisher {

        public var objectWillChange: ObservableObjectPublisher {
            var installedPublisher: ObservableObjectPublisher?
            var reflection: Mirror? = Mirror(reflecting: self)
            while let aClass = reflection {
                for (_, property) in aClass.children {
                    guard let property = property as? any _ObservableObjectProperty else {
                        continue
                    }

                    if let alreadyInstalledPublisher = property.objectWillChange {
                        installedPublisher = alreadyInstalledPublisher
                        break
                    }

                    var lazilyCreatedPublisher: ObjectWillChangePublisher {
                        if let publisher = installedPublisher {
                            return publisher
                        }
                        let publisher = ObservableObjectPublisher()
                        installedPublisher = publisher
                        return publisher
                    }

                    property.objectWillChange = lazilyCreatedPublisher

                }
                reflection = aClass.superclassMirror
            }
            return installedPublisher ?? ObservableObjectPublisher()
        }
    }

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
    private class Conduit: Hashable {

        fileprivate func send() {
            abstractMethod()
        }

        fileprivate static func == (lhs: Conduit, rhs: Conduit) -> Bool {
            return lhs === rhs
        }

        fileprivate func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @safe
    private final class Inner<Downstream: Subscriber>: Conduit,
        Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Void, Downstream.Failure == Never {
        private enum State {
            case initialized
            case active
            case terminal
        }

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
