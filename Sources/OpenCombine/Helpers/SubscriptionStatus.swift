internal enum SubscriptionStatus {
    case awaitingSubscription
    case subscribed(any Subscription)
    case pendingTerminal(any Subscription)
    case terminal
}

extension SubscriptionStatus {
    internal var isAwaitingSubscription: Bool {
        switch self {
        case .awaitingSubscription:
            return true

        default:
            return false
        }
    }

    internal var subscription: any Subscription? {
        switch self {
        case .awaitingSubscription, .terminal:
            return nil

        case .subscribed(let subscription), .pendingTerminal(let subscription):
            return subscription
        }
    }
}
