extension Publishers.CompactMap {
    struct Inner<Downstream: Subscriber>: Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Upstream.Failure == Downstream.Failure {
        private let downstream: Downstream
        private let filter: (Input) -> Downstream.Input?

        let combineIdentifier = CombineIdentifier()

        init(downstream: Downstream, filter: @escaping (Input) -> Downstream.Input?) {
            self.downstream = downstream
            self.filter = filter
        }
    }
}

extension Publishers.CompactMap.Inner {
    typealias Input = Upstream.Output

    typealias Failure = Upstream.Failure

    func receive(subscription: any Subscription) {
        downstream.receive(subscription: subscription)
    }

    func receive(_ input: Input) -> Subscribers.Demand {
        if let output = filter(input) {
            return downstream.receive(output)
        }
        return .max(1)
    }

    func receive(completion: Subscribers.Completion<Failure>) {
        downstream.receive(completion: completion)
    }

    var description: String { return "CompactMap" }

    var customMirror: Mirror {
        return Mirror(self, children: EmptyCollection())
    }

    var playgroundDescription: Any { return description }
}
