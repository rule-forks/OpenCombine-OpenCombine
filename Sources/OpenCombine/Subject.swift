public protocol Subject<Output, Failure>: AnyObject, Publisher {

    func send(_ value: Output)

    func send(completion: Subscribers.Completion<Failure>)

    func send(subscription: any Subscription)
}
