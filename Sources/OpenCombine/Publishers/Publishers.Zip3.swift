// swiftlint:disable large_tuple

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public struct Zip3<
        UpstreamA: Publisher,
        UpstreamB: Publisher,
        UpstreamC: Publisher
    >: Publisher
    where
        UpstreamA.Failure == UpstreamB.Failure,
        UpstreamB.Failure == UpstreamC.Failure
    {
        public typealias Output = (UpstreamA.Output, UpstreamB.Output, UpstreamC.Output)

        public typealias Failure = UpstreamA.Failure

        public let a: UpstreamA

        public let b: UpstreamB

        public let c: UpstreamC

        public init(_ a: UpstreamA, _ b: UpstreamB, _ c: UpstreamC) {
            self.a = a
            self.b = b
            self.c = c
        }

        public func receive<Downstream>(subscriber: Downstream)
        where
            Downstream: Subscriber,
            UpstreamC.Failure == Downstream.Failure,
            Downstream.Input == (UpstreamA.Output, UpstreamB.Output, UpstreamC.Output)
        {
            _ = Inner<Downstream>(downstream: subscriber, a, b, c)
        }
    }
}

extension Publishers.Zip3 {
    private class Inner<Downstream: Subscriber>: ZipInnerBase<Downstream>
    where
        Downstream.Failure == Failure,
        Downstream.Input == (UpstreamA.Output, UpstreamB.Output, UpstreamC.Output)
    {
        private lazy var aSubscriber = ZipChildSubscriber<UpstreamA, Downstream>(self, 0)
        private lazy var bSubscriber = ZipChildSubscriber<UpstreamB, Downstream>(self, 1)
        private lazy var cSubscriber = ZipChildSubscriber<UpstreamC, Downstream>(self, 2)

        init(downstream: Downstream, _ a: UpstreamA, _ b: UpstreamB, _ c: UpstreamC) {
            super.init(downstream: downstream)

            a.subscribe(aSubscriber)
            b.subscribe(bSubscriber)
            c.subscribe(cSubscriber)
        }

        override internal var upstreamSubscriptions: [any ZipChildSubscription] {
            return [aSubscriber, bSubscriber, cSubscriber]
        }

        override internal func dequeueValue() -> Downstream.Input {
            return (
                aSubscriber.dequeueValue(),
                bSubscriber.dequeueValue(),
                cSubscriber.dequeueValue()
            )
        }
    }
}
