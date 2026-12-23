#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Subscribers {

    @safe
    public final class Assign<Root, Input>: Subscriber,
        Cancellable,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    {
        public typealias Failure = Never

        private let lock = unsafe UnfairLock.allocate()

        public private(set) var object: Root?

        public let keyPath: ReferenceWritableKeyPath<Root, Input>

        private var status = SubscriptionStatus.awaitingSubscription

        public var description: String { return "Assign \(Root.self)." }

        public var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("object", object as Any),
                ("keyPath", keyPath),
                ("status", status as Any),
            ]
            return Mirror(self, children: children)
        }

        public var playgroundDescription: Any { return description }

        public init(object: Root, keyPath: ReferenceWritableKeyPath<Root, Input>) {
            self.object = object
            self.keyPath = keyPath
        }

        deinit {
            unsafe lock.deallocate()
        }

        public func receive(subscription: any Subscription) {
            unsafe lock.lock()
            guard case .awaitingSubscription = status else {
                unsafe lock.unlock()
                subscription.cancel()
                return
            }
            status = .subscribed(subscription)
            unsafe lock.unlock()
            subscription.request(.unlimited)
        }

        public func receive(_ value: Input) -> Subscribers.Demand {
            unsafe lock.lock()
            guard case .subscribed = status, let object = self.object else {
                unsafe lock.unlock()
                return .none
            }
            unsafe lock.unlock()
            object[keyPath: keyPath] = value
            return .none
        }

        public func receive(completion: Subscribers.Completion<Never>) {
            unsafe lock.lock()
            guard case .subscribed = status else {
                unsafe lock.unlock()
                return
            }
            terminateAndConsumeLock()
        }

        public func cancel() {
            unsafe lock.lock()
            guard case .subscribed(let subscription) = status else {
                unsafe lock.unlock()
                return
            }
            terminateAndConsumeLock()
            subscription.cancel()
        }

        private func terminateAndConsumeLock() {
            #if DEBUG
                unsafe lock.assertOwner()
            #endif
            status = .terminal

            withExtendedLifetime(object) {
                object = nil
                unsafe lock.unlock()
            }
        }
    }
}

extension Publisher where Failure == Never {

    public func assign<Root>(
        to keyPath: ReferenceWritableKeyPath<Root, Output>,
        on object: Root
    ) -> AnyCancellable {
        let subscriber = Subscribers.Assign(object: object, keyPath: keyPath)
        subscribe(subscriber)
        return AnyCancellable(subscriber)
    }
}
