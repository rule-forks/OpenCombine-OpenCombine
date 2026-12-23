public struct ImmediateScheduler: Scheduler, Sendable {}

extension ImmediateScheduler {
    public typealias SchedulerOptions = Never

    public static let shared = ImmediateScheduler()

    @inlinable
    public func schedule(options: SchedulerOptions?, _ action: @escaping () -> Void) {
        action()
    }

    public var now: SchedulerTimeType { return SchedulerTimeType() }

    public var minimumTolerance: SchedulerTimeType.Stride { return 0 }

    public func schedule(
        after date: SchedulerTimeType,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) {
        action()
    }

    public func schedule(
        after date: SchedulerTimeType,
        interval: SchedulerTimeType.Stride,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        action()
        return Subscriptions.empty
    }
}
