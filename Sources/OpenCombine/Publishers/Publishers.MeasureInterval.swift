#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func measureInterval<Context: Scheduler>(
        using scheduler: Context,
        options: Context.SchedulerOptions? = nil
    ) -> Publishers.MeasureInterval<Self, Context> {
        return .init(upstream: self, scheduler: scheduler)
    }
}

extension Publishers {

    public struct MeasureInterval<Upstream: Publisher, Context: Scheduler>: Publisher {
        public let upstream: Upstream

        public let scheduler: Context

        public init(upstream: Upstream, scheduler: Context) {
            self.upstream = upstream
            self.scheduler = scheduler
        }
    }
}

extension Publishers.MeasureInterval {
    public typealias Output = Context.SchedulerTimeType.Stride

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where
        Upstream.Failure == Downstream.Failure,
        Downstream.Input == Context.SchedulerTimeType.Stride
    {
        upstream.subscribe(Inner(scheduler: scheduler, downstream: subscriber))
    }
}
