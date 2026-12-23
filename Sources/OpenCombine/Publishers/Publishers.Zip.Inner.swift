#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers.Zip {
    class Inner<Downstream: Subscriber>: ZipInnerBase<Downstream>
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
