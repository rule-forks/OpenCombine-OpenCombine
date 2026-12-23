public protocol Publisher<Output, Failure> {

    associatedtype Output

    associatedtype Failure: Swift.Error

    func receive<Subscriber: OpenCombine.Subscriber>(subscriber: Subscriber)
    where Failure == Subscriber.Failure, Output == Subscriber.Input
}

extension Publisher {

    public func subscribe<Subscriber: OpenCombine.Subscriber>(_ subscriber: Subscriber)
    where Failure == Subscriber.Failure, Output == Subscriber.Input {
        if let hook = DebugHook.getGlobalHook() {
            if var marker = subscriber as? any SubscriberTapMarker {
                guard
                    let anySubscriber = marker.inner
                        as? AnySubscriber<Subscriber.Input, Subscriber.Failure>
                else {
                    preconditionFailure("A tap marker's inner subscriber has another type")
                }
                hook.willReceive(publisher: self, subscriber: anySubscriber)
                receive(subscriber: subscriber)
                hook.didReceive(publisher: self, subscriber: anySubscriber)
            } else {
                let tap = SubscriberTap(subscriber: subscriber)
                hook.willReceive(publisher: self, subscriber: subscriber)
                receive(subscriber: tap)
                hook.didReceive(publisher: self, subscriber: subscriber)
            }
        } else {
            receive(subscriber: subscriber)
        }
    }

    public func subscribe<Subject: OpenCombine.Subject>(
        _ subject: Subject
    ) -> AnyCancellable
    where Failure == Subject.Failure, Output == Subject.Output {
        let subscriber = SubjectSubscriber(subject)
        self.subscribe(subscriber)
        return AnyCancellable(subscriber)
    }
}

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func buffer(
        size: Int,
        prefetch: Publishers.PrefetchStrategy,
        whenFull: Publishers.BufferingStrategy<Failure>
    ) -> Publishers.Buffer<Self> {
        return .init(
            upstream: self,
            size: size,
            prefetch: prefetch,
            whenFull: whenFull
        )
    }
}
