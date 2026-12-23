extension Publisher {

    @inlinable
    public func eraseToAnyPublisher() -> AnyPublisher<Output, Failure> {
        return .init(self)
    }
}

public struct AnyPublisher<Output, Failure: Swift.Error>: CustomStringConvertible,
    CustomPlaygroundDisplayConvertible
{
    @usableFromInline
    internal let box: PublisherBoxBase<Output, Failure>

    @inlinable
    public init<PublisherType: Publisher>(_ publisher: PublisherType)
    where Output == PublisherType.Output, Failure == PublisherType.Failure {
        box =
            if let erased = publisher as? AnyPublisher<Output, Failure> {
                erased.box
            } else {
                PublisherBox(base: publisher)
            }
    }
}

extension AnyPublisher: Publisher {

    @inlinable
    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Output == Downstream.Input, Failure == Downstream.Failure {
        box.receive(subscriber: subscriber)
    }
}

extension AnyPublisher {

    public var description: String {
        return "AnyPublisher"
    }

    public var playgroundDescription: Any {
        return description
    }
}
