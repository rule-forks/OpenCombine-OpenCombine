@usableFromInline
internal final class PublisherBox<PublisherType: Publisher>: PublisherBoxBase<PublisherType.Output, PublisherType.Failure> {
    @usableFromInline
    internal let base: PublisherType

    @inlinable
    internal init(base: PublisherType) {
        self.base = base
        super.init()
    }

    @inlinable
    override internal func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Failure == Downstream.Failure, Output == Downstream.Input {
        base.receive(subscriber: subscriber)
    }
}
