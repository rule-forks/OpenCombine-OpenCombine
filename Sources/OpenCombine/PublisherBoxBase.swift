@usableFromInline
internal class PublisherBoxBase<Output, Failure: Swift.Error>: Publisher {

    @inlinable
    internal init() {}

    @usableFromInline
    internal func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Failure == Downstream.Failure, Output == Downstream.Input {
        abstractMethod()
    }
}
