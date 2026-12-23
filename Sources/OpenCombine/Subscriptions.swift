public enum Subscriptions {}

extension Subscriptions {

    public static var empty: any Subscription { _EmptySubscription.singleton }
}

extension Subscriptions {
    fileprivate struct _EmptySubscription: Subscription,
        Sendable,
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

    fileprivate static let singleton = Subscriptions._EmptySubscription()

    fileprivate var description: String { return "Empty" }

    fileprivate var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

    fileprivate var playgroundDescription: Any { return description }
}
