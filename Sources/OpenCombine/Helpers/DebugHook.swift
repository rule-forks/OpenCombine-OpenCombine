#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif
@safe

internal final class DebugHook {

    private let lock = unsafe UnfairLock.allocate()

    private var handlers = Set<Handler>()

    private init() {}

    deinit {
        unsafe lock.deallocate()
    }
}

extension DebugHook {

    fileprivate struct Handler: Hashable {
        let handler: any _Introspection
    }

    internal static func getGlobalHook() -> DebugHook? {
        unsafe globalLock.lock()
        defer { unsafe globalLock.unlock() }
        return unsafe globalHook
    }

    internal static func enable(_ handler: some _Introspection) {
        let hook: DebugHook
        unsafe DebugHook.globalLock.lock()
        defer { unsafe DebugHook.globalLock.unlock() }
        if let _hook = unsafe DebugHook.globalHook {
            hook = _hook
        } else {
            hook = DebugHook()
            unsafe DebugHook.globalHook = hook
        }
        unsafe hook.lock.lock()
        defer { unsafe hook.lock.unlock() }
        hook.handlers.insert(Handler(handler: handler))
    }

    internal static func disable(_ handler: some _Introspection) {
        unsafe DebugHook.globalLock.lock()
        defer { unsafe DebugHook.globalLock.unlock() }
        guard let hook = unsafe DebugHook.globalHook else { return }
        unsafe hook.lock.lock()
        hook.handlers.remove(Handler(handler: handler))
        let noMoreHandlers = hook.handlers.isEmpty
        unsafe hook.lock.unlock()
        if noMoreHandlers {
            unsafe DebugHook.globalHook = nil
        }
    }

    internal static func handlerIsEnabled(_ handler: some _Introspection) -> Bool {
        unsafe DebugHook.globalLock.lock()
        defer { unsafe DebugHook.globalLock.unlock() }
        guard let hook = unsafe DebugHook.globalHook else { return false }
        unsafe hook.lock.lock()
        defer { unsafe hook.lock.unlock() }
        return hook.handlers.contains(Handler(handler: handler))
    }

    // SAFETY: read and written only while `globalLock` is held.
    nonisolated(unsafe) private static var globalHook: DebugHook?

    // SAFETY: allocated once, never reassigned or deallocated; the lock synchronizes its own use.
    nonisolated(unsafe) private static let globalLock = unsafe UnfairLock.allocate()

    internal var debugHandlers: [any _Introspection] {
        unsafe lock.lock()
        defer { unsafe lock.unlock() }
        return handlers.map { $0.handler }
    }

    internal func willReceive<Upstream: Publisher, Downstream: Subscriber>(
        publisher: Upstream,
        subscriber: Downstream
    ) where Upstream.Failure == Downstream.Failure, Upstream.Output == Downstream.Input {
        for debugHandler in debugHandlers {
            debugHandler.willReceive(publisher: publisher, subscriber: subscriber)
        }
    }

    internal func didReceive<Upstream: Publisher, Downstream: Subscriber>(
        publisher: Upstream,
        subscriber: Downstream
    ) where Upstream.Failure == Downstream.Failure, Upstream.Output == Downstream.Input {
        for debugHandler in debugHandlers {
            debugHandler.didReceive(publisher: publisher, subscriber: subscriber)
        }
    }

    internal func willReceive<Downstream: Subscriber>(
        subscriber: Downstream,
        subscription: some Subscription
    ) {
        for debugHandler in debugHandlers {
            debugHandler.willReceive(subscriber: subscriber, subscription: subscription)
        }
    }

    internal func didReceive<Downstream: Subscriber>(
        subscriber: Downstream,
        subscription: some Subscription
    ) {
        for debugHandler in debugHandlers {
            debugHandler.didReceive(subscriber: subscriber, subscription: subscription)
        }
    }

    internal func willReceive<Downstream: Subscriber>(
        subscriber: Downstream,
        input: Downstream.Input
    ) {
        for debugHandler in debugHandlers {
            debugHandler.willReceive(subscriber: subscriber, input: input)
        }
    }

    internal func didReceive<Downstream: Subscriber>(
        subscriber: Downstream,
        input: Downstream.Input,
        resultingDemand: Subscribers.Demand
    ) {
        for debugHandler in debugHandlers {
            debugHandler.didReceive(
                subscriber: subscriber,
                input: input,
                resultingDemand: resultingDemand
            )
        }
    }

    internal func willReceive<Downstream: Subscriber>(
        subscriber: Downstream,
        completion: Subscribers.Completion<Downstream.Failure>
    ) {
        for debugHandler in debugHandlers {
            debugHandler.willReceive(subscriber: subscriber, completion: completion)
        }
    }

    internal func didReceive<Downstream: Subscriber>(
        subscriber: Downstream,
        completion: Subscribers.Completion<Downstream.Failure>
    ) {
        for debugHandler in debugHandlers {
            debugHandler.didReceive(subscriber: subscriber, completion: completion)
        }
    }

    internal func willRequest(subscription: some Subscription, demand: Subscribers.Demand) {
        for debugHandler in debugHandlers {
            debugHandler.willRequest(subscription: subscription, demand)
        }
    }

    internal func didRequest(subscription: some Subscription, demand: Subscribers.Demand) {
        for debugHandler in debugHandlers {
            debugHandler.didRequest(subscription: subscription, demand)
        }
    }

    internal func willCancel(subscription: some Subscription) {
        for debugHandler in debugHandlers {
            debugHandler.willCancel(subscription: subscription)
        }
    }

    internal func didCancel(subscription: some Subscription) {
        for debugHandler in debugHandlers {
            debugHandler.didCancel(subscription: subscription)
        }
    }
}

extension DebugHook.Handler {
    fileprivate static func == (lhs: DebugHook.Handler, rhs: DebugHook.Handler) -> Bool {
        return lhs.handler === rhs.handler
    }

    fileprivate func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(handler))
    }
}
