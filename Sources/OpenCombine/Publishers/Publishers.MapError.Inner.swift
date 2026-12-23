extension Publishers.MapError {

    struct Inner<Downstream: Subscriber>: Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Upstream.Output == Downstream.Input {
        typealias Input = Upstream.Output
        typealias Failure = Upstream.Failure

        private let downstream: Downstream
        private let map: (Upstream.Failure) -> Downstream.Failure

        let combineIdentifier = CombineIdentifier()

        init(
            downstream: Downstream,
            map: @escaping (Upstream.Failure) -> Downstream.Failure
        ) {
            self.downstream = downstream
            self.map = map
        }
    }
}

extension Publishers.MapError.Inner {
    var description: String { return "MapError" }

    var customMirror: Mirror { return Mirror(self, children: EmptyCollection()) }

    var playgroundDescription: Any { return description }

    func receive(subscription: any Subscription) {
        downstream.receive(subscription: subscription)
    }

    func receive(_ input: Input) -> Subscribers.Demand {
        return downstream.receive(input)
    }

    func receive(completion: Subscribers.Completion<Upstream.Failure>) {
        switch completion {
        case .finished:
            downstream.receive(completion: .finished)

        case .failure(let error):
            downstream.receive(completion: .failure(map(error)))
        }
    }
}
