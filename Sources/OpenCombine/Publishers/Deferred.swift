public struct Deferred<DeferredPublisher: Publisher>: Publisher {

    public let createPublisher: () -> DeferredPublisher

    public init(createPublisher: @escaping () -> DeferredPublisher) {
        self.createPublisher = createPublisher
    }
}

extension Deferred {

    public typealias Output = DeferredPublisher.Output

    public typealias Failure = DeferredPublisher.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where
        Failure == Downstream.Failure,
        Output == Downstream.Input
    {
        let deferredPublisher = createPublisher()
        deferredPublisher.subscribe(subscriber)
    }
}
