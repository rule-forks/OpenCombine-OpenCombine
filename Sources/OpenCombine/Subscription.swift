public protocol Subscription: Cancellable, CustomCombineIdentifierConvertible {

    func request(_ demand: Subscribers.Demand)
}
