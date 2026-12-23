public import Foundation
public import OpenCombine

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension NotificationCenter {

    public struct OCombine {

        public let center: NotificationCenter

        public init(_ center: NotificationCenter) {
            self.center = center
        }

        public struct Publisher: OpenCombine.Publisher {

            public typealias Output = Notification

            public typealias Failure = Never

            public let center: NotificationCenter

            public let name: Notification.Name

            public let object: AnyObject?

            public init(
                center: NotificationCenter,
                name: Notification.Name,
                object: AnyObject? = nil
            ) {
                self.center = center
                self.name = name
                self.object = object
            }

            public func receive<Downstream: Subscriber>(subscriber: Downstream)
            where Downstream.Failure == Never, Downstream.Input == Notification {
                let subscription = Notification.Subscription(
                    center: center,
                    name: name,
                    object: object,
                    downstream: subscriber
                )
                subscriber.receive(subscription: subscription)
            }
        }

        public func publisher(
            for name: Notification.Name,
            object: AnyObject? = nil
        ) -> Publisher {
            return .init(center: center, name: name, object: object)
        }
    }

    #if !canImport(Combine)
        public typealias Publisher = OCombine.Publisher
    #endif
}

extension NotificationCenter {

    public var ocombine: OCombine { return .init(self) }

    #if !canImport(Combine)
        public func publisher(
            for name: Notification.Name,
            object: AnyObject? = nil
        ) -> OCombine.Publisher {
            return ocombine.publisher(for: name, object: object)
        }
    #endif
}

extension NotificationCenter.OCombine.Publisher: Equatable {
    public static func == (
        lhs: NotificationCenter.OCombine.Publisher,
        rhs: NotificationCenter.OCombine.Publisher
    ) -> Bool {
        return lhs.center == rhs.center && lhs.name == rhs.name && lhs.object === rhs.object
    }
}

extension Notification {
    @safe
    fileprivate final class Subscription<Downstream: Subscriber>: OpenCombine.Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible,
        // SAFETY: `lock` guards `demand`, `center`, `object` and `observation`; `downstreamLock` serializes delivery.
        @unchecked Sendable
    where Downstream.Input == Notification, Downstream.Failure == Never {
        private let lock = unsafe UnfairLock.allocate()

        fileprivate let downstreamLock = unsafe UnfairRecursiveLock.allocate()

        fileprivate var demand = Subscribers.Demand.none

        private var center: NotificationCenter?

        private let name: Name

        private var object: AnyObject?

        private var observation: AnyObject?

        fileprivate init(
            center: NotificationCenter,
            name: Notification.Name,
            object: AnyObject?,
            downstream: Downstream
        ) {
            self.center = center
            self.name = name
            self.object = object
            nonisolated(unsafe) let downstream = downstream
            self.observation =
                center
                .addObserver(forName: name, object: object, queue: nil) { [weak self] in
                    unsafe self?.didReceiveNotification($0, downstream: downstream)
                }
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        private func didReceiveNotification(
            _ notification: Notification,
            downstream: Downstream
        ) {
            unsafe lock.lock()
            guard demand > 0 else {
                unsafe lock.unlock()
                return
            }
            demand -= 1
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            let newDemand = downstream.receive(notification)
            unsafe downstreamLock.unlock()
            unsafe lock.lock()
            demand += newDemand
            unsafe lock.unlock()
        }

        func request(_ demand: Subscribers.Demand) {
            unsafe lock.lock()
            self.demand += demand
            unsafe lock.unlock()
        }

        func cancel() {
            unsafe lock.lock()
            guard let center = self.center.take(),
                let observation = self.observation.take()
            else {
                unsafe lock.unlock()
                return
            }
            self.object = nil
            unsafe lock.unlock()
            center.removeObserver(observation)
        }

        fileprivate var description: String { return "NotificationCenter Observer" }

        fileprivate var customMirror: Mirror {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            let children: [Mirror.Child] = [
                ("center", center as Any),
                ("name", name),
                ("object", object as Any),
                ("demand", demand),
            ]
            return Mirror(self, children: children)
        }

        fileprivate var playgroundDescription: Any { return description }
    }
}
