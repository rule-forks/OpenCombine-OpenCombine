// swiftlint:disable large_tuple

extension Publisher {
    public func map<Result>(
        _ keyPath: KeyPath<Output, Result>
    ) -> Publishers.MapKeyPath<Self, Result> {
        return .init(
            upstream: self,
            keyPath: keyPath
        )
    }
    public func map<Result0, Result1>(
        _ keyPath0: KeyPath<Output, Result0>,
        _ keyPath1: KeyPath<Output, Result1>
    ) -> Publishers.MapKeyPath2<Self, Result0, Result1> {
        return .init(
            upstream: self,
            keyPath0: keyPath0,
            keyPath1: keyPath1
        )
    }
    public func map<Result0, Result1, Result2>(
        _ keyPath0: KeyPath<Output, Result0>,
        _ keyPath1: KeyPath<Output, Result1>,
        _ keyPath2: KeyPath<Output, Result2>
    ) -> Publishers.MapKeyPath3<Self, Result0, Result1, Result2> {
        return .init(
            upstream: self,
            keyPath0: keyPath0,
            keyPath1: keyPath1,
            keyPath2: keyPath2
        )
    }
}

extension Publishers {

    public struct MapKeyPath<Upstream: Publisher, Output>: Publisher {

        public typealias Failure = Upstream.Failure

        public let upstream: Upstream

        public let keyPath: KeyPath<Upstream.Output, Output>

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Output == Downstream.Input, Failure == Downstream.Failure {
            upstream.subscribe(Inner(downstream: subscriber, parent: self))
        }
    }

}

extension Publishers.MapKeyPath {

    private struct Inner<Downstream: Subscriber>: Subscriber,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Output, Downstream.Failure == Upstream.Failure {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        private let downstream: Downstream

        private let keyPath: KeyPath<Input, Output>

        let combineIdentifier = CombineIdentifier()

        fileprivate init(
            downstream: Downstream,
            parent: Publishers.MapKeyPath<Upstream, Output>
        ) {
            self.downstream = downstream
            self.keyPath = parent.keyPath
        }

        func receive(subscription: any Subscription) {
            downstream.receive(subscription: subscription)
        }

        func receive(_ input: Input) -> Subscribers.Demand {
            let output = (input[keyPath: keyPath])
            return downstream.receive(output)
        }

        func receive(completion: Subscribers.Completion<Failure>) {
            downstream.receive(completion: completion)
        }

        var description: String { return "ValueForKey" }

        var customMirror: Mirror {
            let children: [Mirror.Child] = [
                ("keyPath", keyPath)
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}
