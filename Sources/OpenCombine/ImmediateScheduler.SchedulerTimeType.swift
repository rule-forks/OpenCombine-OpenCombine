extension ImmediateScheduler {
    public struct SchedulerTimeType: Strideable {
    }
}

extension ImmediateScheduler.SchedulerTimeType {
    public func distance(to other: ImmediateScheduler.SchedulerTimeType) -> Stride { return 0 }

    public func advanced(by _: Stride) -> ImmediateScheduler.SchedulerTimeType {
        return ImmediateScheduler.SchedulerTimeType()
    }
}
