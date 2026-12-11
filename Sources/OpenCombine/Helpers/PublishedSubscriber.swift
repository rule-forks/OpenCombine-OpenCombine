internal struct PublishedSubscriber<Value>: Subscriber {

    internal let combineIdentifier = CombineIdentifier()

    private weak var subject: PublishedSubject<Value>?

    internal init(_ subject: PublishedSubject<Value>) {
        self.subject = subject
    }
}

extension PublishedSubscriber {

    internal typealias Input = Value

    internal typealias Failure = Never

    internal func receive(subscription: any Subscription) {
        subject?.send(subscription: subscription)
    }

    internal func receive(_ input: Value) -> Subscribers.Demand {
        subject?.send(input)
        return .none
    }

    internal func receive(completion: Subscribers.Completion<Never>) {}
}
