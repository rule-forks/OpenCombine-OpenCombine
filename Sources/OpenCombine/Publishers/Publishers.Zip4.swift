// swiftlint:disable large_tuple

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public struct Zip4<
        UpstreamA: Publisher,
        UpstreamB: Publisher,
        UpstreamC: Publisher,
        UpstreamD: Publisher
    >: Publisher
    where
        UpstreamA.Failure == UpstreamB.Failure,
        UpstreamB.Failure == UpstreamC.Failure,
        UpstreamC.Failure == UpstreamD.Failure
    {

        public typealias Output = (
            UpstreamA.Output,
            UpstreamB.Output,
            UpstreamC.Output,
            UpstreamD.Output
        )

        public typealias Failure = UpstreamA.Failure

        public let a: UpstreamA

        public let b: UpstreamB

        public let c: UpstreamC

        public let d: UpstreamD

        public init(_ a: UpstreamA, _ b: UpstreamB, _ c: UpstreamC, _ d: UpstreamD) {
            self.a = a
            self.b = b
            self.c = c
            self.d = d
        }

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            UpstreamD.Failure == Downstream.Failure,
            Downstream.Input == (
                UpstreamA.Output,
                UpstreamB.Output,
                UpstreamC.Output,
                UpstreamD.Output
            )
        {
            _ = Inner<Downstream>(downstream: subscriber, a, b, c, d)
        }
    }
}

extension Publishers.Zip4 {
    private class Inner<Downstream: Subscriber>: ZipInnerBase<Downstream>
    where
        Downstream.Failure == Failure,
        Downstream.Input == (
            UpstreamA.Output,
            UpstreamB.Output,
            UpstreamC.Output,
            UpstreamD.Output
        )
    {
        private lazy var aSubscriber = ZipChildSubscriber<UpstreamA, Downstream>(self, 0)
        private lazy var bSubscriber = ZipChildSubscriber<UpstreamB, Downstream>(self, 1)
        private lazy var cSubscriber = ZipChildSubscriber<UpstreamC, Downstream>(self, 2)
        private lazy var dSubscriber = ZipChildSubscriber<UpstreamD, Downstream>(self, 3)

        init(
            downstream: Downstream,
            _ a: UpstreamA,
            _ b: UpstreamB,
            _ c: UpstreamC,
            _ d: UpstreamD
        ) {
            super.init(downstream: downstream)

            a.subscribe(aSubscriber)
            b.subscribe(bSubscriber)
            c.subscribe(cSubscriber)
            d.subscribe(dSubscriber)
        }

        override internal var upstreamSubscriptions: [any ZipChildSubscription] {
            return [aSubscriber, bSubscriber, cSubscriber, dSubscriber]
        }

        override internal func dequeueValue() -> Downstream.Input {
            return (
                aSubscriber.dequeueValue(),
                bSubscriber.dequeueValue(),
                cSubscriber.dequeueValue(),
                dSubscriber.dequeueValue()
            )
        }
    }
}
