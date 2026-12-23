@usableFromInline
internal class AnySubscriberBase<Input, Failure: Swift.Error>: Subscriber {

    @inline(__always)
    @inlinable
    internal init() {}

    @inline(__always)
    @inlinable
    deinit {}

    @usableFromInline
    internal func receive(subscription: any Subscription) {
        abstractMethod()
    }

    @usableFromInline
    internal func receive(_ input: Input) -> Subscribers.Demand {
        abstractMethod()
    }

    @usableFromInline
    internal func receive(completion: Subscribers.Completion<Failure>) {
        abstractMethod()
    }
}
