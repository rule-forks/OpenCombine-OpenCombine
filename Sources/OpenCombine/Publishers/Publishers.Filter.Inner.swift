extension Publishers.Filter {
    struct Inner<Downstream: Subscriber>: Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Upstream.Output == Downstream.Input, Upstream.Failure == Downstream.Failure {
        private let downstream: Downstream
        private let filter: (Input) -> Bool

        let combineIdentifier = CombineIdentifier()

        init(downstream: Downstream, filter: @escaping (Input) -> Bool) {
            self.downstream = downstream
            self.filter = filter
        }
    }
}

extension Publishers.Filter.Inner {
    typealias Input = Upstream.Output

    typealias Failure = Upstream.Failure

    func receive(subscription: any Subscription) {
        downstream.receive(subscription: subscription)
    }

    func receive(_ input: Input) -> Subscribers.Demand {
        if filter(input) {
            return downstream.receive(input)
        }
        return .max(1)
    }

    func receive(completion: Subscribers.Completion<Failure>) {
        downstream.receive(completion: completion)
    }

    var description: String { return "Filter" }

    var customMirror: Mirror {
        return Mirror(self, children: EmptyCollection())
    }

    var playgroundDescription: Any { return description }
}
