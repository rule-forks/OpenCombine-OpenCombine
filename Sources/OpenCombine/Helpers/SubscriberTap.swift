internal protocol SubscriberTapMarker {
    var inner: Any { mutating get }
}

internal struct SubscriberTap<Subscriber: OpenCombine.Subscriber>: OpenCombine.Subscriber,
    CustomStringConvertible,
    SubscriberTapMarker
{

    private let subscriber: Subscriber

    internal lazy var inner: Any = AnySubscriber(self.subscriber)

    internal init(subscriber: Subscriber) {
        self.subscriber = subscriber
    }
}

extension SubscriberTap {
    internal typealias Input = Subscriber.Input

    internal typealias Failure = Subscriber.Failure

    internal var combineIdentifier: CombineIdentifier {
        return subscriber.combineIdentifier
    }

    internal func receive(subscription: any Subscription) {
        let hook = DebugHook.getGlobalHook()
        if let subscriptionTap = subscription as? SubscriptionTap {
            hook?.willReceive(
                subscriber: subscriber,
                subscription: subscriptionTap.subscription
            )
            subscriber.receive(subscription: subscriptionTap)
            hook?.didReceive(
                subscriber: subscriber,
                subscription: subscriptionTap.subscription
            )
        } else {
            hook?.willReceive(subscriber: subscriber, subscription: subscription)
            subscriber
                .receive(subscription: SubscriptionTap(subscription: subscription))
            hook?.didReceive(subscriber: subscriber, subscription: subscription)
        }
    }

    internal func receive(_ input: Input) -> Subscribers.Demand {
        let hook = DebugHook.getGlobalHook()
        hook?.willReceive(subscriber: subscriber, input: input)
        let newDemand = subscriber.receive(input)
        hook?.didReceive(
            subscriber: subscriber,
            input: input,
            resultingDemand: newDemand
        )
        return newDemand
    }

    internal func receive(completion: Subscribers.Completion<Subscriber.Failure>) {
        let hook = DebugHook.getGlobalHook()
        hook?.willReceive(subscriber: subscriber, completion: completion)
        subscriber.receive(completion: completion)
        hook?.didReceive(subscriber: subscriber, completion: completion)
    }

    internal var description: String {
        return String(describing: subscriber)
    }
}
