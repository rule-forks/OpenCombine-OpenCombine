@usableFromInline
internal final class ClosureBasedAnySubscriber<Input, Failure: Swift.Error>: AnySubscriberBase<Input, Failure> {
    @usableFromInline
    internal let receiveSubscriptionThunk: (any Subscription) -> Void

    @usableFromInline
    internal let receiveValueThunk: (Input) -> Subscribers.Demand

    @usableFromInline
    internal let receiveCompletionThunk: (Subscribers.Completion<Failure>) -> Void

    @inlinable
    internal init(
        _ rcvSubscription: @escaping (any Subscription) -> Void,
        receiveValue: @escaping (Input) -> Subscribers.Demand,
        receiveCompletion: @escaping (Subscribers.Completion<Failure>) -> Void
    ) {
        receiveSubscriptionThunk = rcvSubscription
        receiveValueThunk = receiveValue
        receiveCompletionThunk = receiveCompletion
    }

    @inlinable
    deinit {}

    @inlinable
    override internal func receive(subscription: any Subscription) {
        receiveSubscriptionThunk(subscription)
    }

    @inlinable
    override internal func receive(_ input: Input) -> Subscribers.Demand {
        return receiveValueThunk(input)
    }

    @inlinable
    override internal func receive(completion: Subscribers.Completion<Failure>) {
        receiveCompletionThunk(completion)
    }
}
