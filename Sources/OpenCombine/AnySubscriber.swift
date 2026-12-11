public struct AnySubscriber<Input, Failure: Swift.Error>: Subscriber,
    CustomStringConvertible,
    CustomReflectable,
    CustomPlaygroundDisplayConvertible
{
    @usableFromInline
    internal let box: AnySubscriberBase<Input, Failure>

    @usableFromInline
    internal let descriptionThunk: () -> String

    @usableFromInline
    internal let customMirrorThunk: () -> Mirror

    @usableFromInline
    internal let playgroundDescriptionThunk: () -> Any

    public let combineIdentifier: CombineIdentifier

    @inline(__always)
    @inlinable
    public init<Subscriber: OpenCombine.Subscriber>(_ subscriber: Subscriber)
    where Input == Subscriber.Input, Failure == Subscriber.Failure {
        if let erased = subscriber as? AnySubscriber<Input, Failure> {
            self = erased
            return
        }

        combineIdentifier = subscriber.combineIdentifier

        box = AnySubscriberBox(subscriber)

        if let description = subscriber as? any CustomStringConvertible {
            descriptionThunk = { description.description }
        } else {
            let fixedDescription = String(describing: type(of: subscriber))
            descriptionThunk = { fixedDescription }
        }

        customMirrorThunk = {
            (subscriber as? any CustomReflectable)?.customMirror
                ?? Mirror(subscriber, children: EmptyCollection())
        }

        if let playgroundDescription = subscriber as? any CustomPlaygroundDisplayConvertible {
            playgroundDescriptionThunk = { playgroundDescription.playgroundDescription }
        } else if let description = subscriber as? any CustomStringConvertible {
            playgroundDescriptionThunk = { description.description }
        } else {
            let fixedDescription = String(describing: type(of: subscriber))
            playgroundDescriptionThunk = { fixedDescription }
        }
    }

    public init<Subject: OpenCombine.Subject>(_ subject: Subject)
    where Input == Subject.Output, Failure == Subject.Failure {
        self.init(SubjectSubscriber(subject))
    }

    @inline(__always)
    @inlinable
    public init(
        receiveSubscription: ((any Subscription) -> Void)? = nil,
        receiveValue: ((Input) -> Subscribers.Demand)? = nil,
        receiveCompletion: ((Subscribers.Completion<Failure>) -> Void)? = nil
    ) {

        box = ClosureBasedAnySubscriber(
            receiveSubscription ?? { _ in },
            receiveValue ?? { _ in .none },
            receiveCompletion ?? { _ in }
        )

        combineIdentifier = CombineIdentifier()
        descriptionThunk = { "Anonymous AnySubscriber" }
        customMirrorThunk = { Mirror(reflecting: "Anonymous AnySubscriber") }
        playgroundDescriptionThunk = { "Anonymous AnySubscriber" }
    }
}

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

@usableFromInline
internal final class AnySubscriberBox<Base: Subscriber>: AnySubscriberBase<Base.Input, Base.Failure> {
    @usableFromInline
    internal let base: Base

    @inlinable
    internal init(_ base: Base) {
        self.base = base
    }

    @inlinable
    deinit {}

    @inlinable
    override internal func receive(subscription: any Subscription) {
        base.receive(subscription: subscription)
    }

    @inlinable
    override internal func receive(_ input: Base.Input) -> Subscribers.Demand {
        return base.receive(input)
    }

    @inlinable
    override internal func receive(completion: Subscribers.Completion<Base.Failure>) {
        base.receive(completion: completion)
    }
}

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
        _ rcvValue: @escaping (Input) -> Subscribers.Demand,
        _ rcvCompletion: @escaping (Subscribers.Completion<Failure>) -> Void
    ) {
        receiveSubscriptionThunk = rcvSubscription
        receiveValueThunk = rcvValue
        receiveCompletionThunk = rcvCompletion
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

extension AnySubscriber {

    public var description: String { return descriptionThunk() }

    public var customMirror: Mirror { return customMirrorThunk() }

    public var playgroundDescription: Any { return playgroundDescriptionThunk() }

    @inline(__always)
    @inlinable
    public func receive(subscription: any Subscription) {
        box.receive(subscription: subscription)
    }

    @inline(__always)
    @inlinable
    public func receive(_ value: Input) -> Subscribers.Demand {
        return box.receive(value)
    }

    @inline(__always)
    @inlinable
    public func receive(completion: Subscribers.Completion<Failure>) {
        box.receive(completion: completion)
    }
}
