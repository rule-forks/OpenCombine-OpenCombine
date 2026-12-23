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
            receiveValue: receiveValue ?? { _ in .none },
            receiveCompletion: receiveCompletion ?? { _ in }
        )

        combineIdentifier = CombineIdentifier()
        descriptionThunk = { "Anonymous AnySubscriber" }
        customMirrorThunk = { Mirror(reflecting: "Anonymous AnySubscriber") }
        playgroundDescriptionThunk = { "Anonymous AnySubscriber" }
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
