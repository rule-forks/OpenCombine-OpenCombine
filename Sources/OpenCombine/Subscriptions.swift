public enum Subscriptions {}

extension Subscriptions {

    public static var empty: any Subscription { unsafe _EmptySubscription.singleton }
}

extension Subscriptions {
    fileprivate struct _EmptySubscription: Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    {
        let combineIdentifier = CombineIdentifier()

        private init() {}
    }
}

extension Subscriptions._EmptySubscription {
    fileprivate func request(_ demand: Subscribers.Demand) {}

    fileprivate func cancel() {}

    // SAFETY: an immutable value, made once; its only stored property is a `let` identifier.
    nonisolated(unsafe) fileprivate static let singleton = Subscriptions._EmptySubscription()

    fileprivate var description: String { return "Empty" }

    fileprivate var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

    fileprivate var playgroundDescription: Any { return description }
}
