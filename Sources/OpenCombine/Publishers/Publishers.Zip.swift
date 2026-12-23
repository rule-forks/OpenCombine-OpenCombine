// swiftlint:disable large_tuple

#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

extension Publishers {

    public struct Zip<UpstreamA: Publisher, UpstreamB: Publisher>: Publisher
    where UpstreamA.Failure == UpstreamB.Failure {

        public typealias Output = (UpstreamA.Output, UpstreamB.Output)

        public typealias Failure = UpstreamA.Failure

        public let a: UpstreamA

        public let b: UpstreamB

        public init(_ a: UpstreamA, _ b: UpstreamB) {
            self.a = a
            self.b = b
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            UpstreamB.Failure == Downstream.Failure,
            Downstream.Input == (UpstreamA.Output, UpstreamB.Output)
        {
            _ = Inner<Downstream>(downstream: subscriber, a, b)
        }
    }

}

extension Publisher {

    public func zip<Other>(_ other: Other) -> Publishers.Zip<Self, Other>
    where Other: Publisher, Self.Failure == Other.Failure {
        return Publishers.Zip(self, other)
    }

    public func zip<Other, Result>(
        _ other: Other,
        _ transform: @escaping (Self.Output, Other.Output) -> Result
    )
        -> Publishers.Map<Publishers.Zip<Self, Other>, Result>
    where Other: Publisher, Self.Failure == Other.Failure {
        return Publishers.Map(upstream: Publishers.Zip(self, other), transform: transform)
    }

    public func zip<Other1, Other2>(
        _ publisher1: Other1,
        _ publisher2: Other2
    )
        -> Publishers.Zip3<Self, Other1, Other2>
    where
        Other1: Publisher,
        Other2: Publisher,
        Self.Failure == Other1.Failure,
        Other1.Failure == Other2.Failure
    {
        return Publishers.Zip3(self, publisher1, publisher2)
    }

    public func zip<Other1, Other2, Result>(
        _ publisher1: Other1,
        _ publisher2: Other2,
        _ transform: @escaping (Self.Output, Other1.Output, Other2.Output) -> Result
    )
        -> Publishers.Map<Publishers.Zip3<Self, Other1, Other2>, Result>
    where
        Other1: Publisher,
        Other2: Publisher,
        Self.Failure == Other1.Failure,
        Other1.Failure == Other2.Failure
    {
        return Publishers.Map(
            upstream: Publishers.Zip3(self, publisher1, publisher2),
            transform: transform
        )
    }

    public func zip<Other1, Other2, Other3>(
        _ publisher1: Other1,
        _ publisher2: Other2,
        _ publisher3: Other3
    )
        -> Publishers.Zip4<Self, Other1, Other2, Other3>
    where
        Other1: Publisher,
        Other2: Publisher,
        Other3: Publisher,
        Self.Failure == Other1.Failure,
        Other1.Failure == Other2.Failure,
        Other2.Failure == Other3.Failure
    {
        return Publishers.Zip4(self, publisher1, publisher2, publisher3)
    }

    public func zip<Other1, Other2, Other3, Result>(
        _ publisher1: Other1,
        _ publisher2: Other2,
        _ publisher3: Other3,
        _ transform:
            @escaping (Self.Output, Other1.Output, Other2.Output, Other3.Output)
            -> Result
    )
        -> Publishers.Map<Publishers.Zip4<Self, Other1, Other2, Other3>, Result>
    where
        Other1: Publisher,
        Other2: Publisher,
        Other3: Publisher,
        Self.Failure == Other1.Failure,
        Other1.Failure == Other2.Failure,
        Other2.Failure == Other3.Failure
    {
        return Publishers.Map(
            upstream: Publishers.Zip4(
                self,
                publisher1,
                publisher2,
                publisher3
            ),
            transform: transform
        )
    }
}

extension Publishers.Zip {
    private class Inner<Downstream: Subscriber>: ZipInnerBase<Downstream>
    where
        Downstream.Failure == Failure,
        Downstream.Input == (UpstreamA.Output, UpstreamB.Output)
    {
        private lazy var aSubscriber = ZipChildSubscriber<UpstreamA, Downstream>(self, 0)
        private lazy var bSubscriber = ZipChildSubscriber<UpstreamB, Downstream>(self, 1)

        init(downstream: Downstream, _ a: UpstreamA, _ b: UpstreamB) {
            super.init(downstream: downstream)

            a.subscribe(aSubscriber)
            b.subscribe(bSubscriber)
        }

        override internal var upstreamSubscriptions: [any ZipChildSubscription] {
            return [aSubscriber, bSubscriber]
        }

        override internal func dequeueValue() -> Downstream.Input {
            return (aSubscriber.dequeueValue(), bSubscriber.dequeueValue())
        }
    }
}
