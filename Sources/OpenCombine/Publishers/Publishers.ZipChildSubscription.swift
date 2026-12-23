extension Array where Element == any ZipChildSubscription {
    func shouldFinish() -> Bool {
        for subscription in self
        where subscription.state == .finished && !subscription.hasValue {
            return true
        }
        return false
    }
}

protocol ZipChildSubscription: AnyObject, Subscription {
    var state: ZipChildState { get set }
    var childIndex: Int { get }
    var hasValue: Bool { get }
}
