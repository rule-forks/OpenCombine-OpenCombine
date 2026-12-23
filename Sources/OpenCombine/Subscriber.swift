public protocol Subscriber<Input, Failure>: CustomCombineIdentifierConvertible {

    associatedtype Input

    associatedtype Failure: Swift.Error

    func receive(subscription: any Subscription)

    func receive(_ input: Input) -> Subscribers.Demand

    func receive(completion: Subscribers.Completion<Failure>)
}
