#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publisher {

    public func subscribe<Context: Scheduler>(
        on scheduler: Context,
        options: Context.SchedulerOptions? = nil
    ) -> Publishers.SubscribeOn<Self, Context> {
        return .init(upstream: self, scheduler: scheduler, options: options)
    }
}

extension Publishers {

    public struct SubscribeOn<Upstream: Publisher, Context: Scheduler>: Publisher {
        public let upstream: Upstream

        public let scheduler: Context

        public let options: Context.SchedulerOptions?

        public init(
            upstream: Upstream,
            scheduler: Context,
            options: Context.SchedulerOptions?
        ) {
            self.upstream = upstream
            self.scheduler = scheduler
            self.options = options
        }
    }
}

extension Publishers.SubscribeOn {
    public typealias Output = Upstream.Output

    public typealias Failure = Upstream.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where
        Upstream.Failure == Downstream.Failure,
        Upstream.Output == Downstream.Input
    {
        let inner = Inner(
            scheduler: scheduler,
            downstream: subscriber,
            options: options
        )
        scheduler.schedule(options: options) {
            upstream.subscribe(inner)
        }
    }
}
