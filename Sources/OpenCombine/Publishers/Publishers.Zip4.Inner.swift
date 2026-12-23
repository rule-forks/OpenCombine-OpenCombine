#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers.Zip4 {
    class Inner<Downstream: Subscriber>: ZipInnerBase<Downstream>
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
