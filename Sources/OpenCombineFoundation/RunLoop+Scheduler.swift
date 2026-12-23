public import Foundation
public import OpenCombine

extension RunLoop {

    public struct OCombine: Scheduler {
        public let runLoop: RunLoop

        public init(_ runLoop: RunLoop) {
            self.runLoop = runLoop
        }
    }

    public var ocombine: OCombine {
        return OCombine(self)
    }
}

extension RunLoop.OCombine {
    public func schedule(options: SchedulerOptions?, _ action: @escaping () -> Void) {
        runLoop.performBlockPortably(action)
    }

    public func schedule(
        after date: SchedulerTimeType,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) {
        let timer = ScheduledTimer(
            fire: date.date,
            interval: 0,
            repeats: false,
            block: { _ in action() }
        )
        timer.tolerance = tolerance.timeInterval
        runLoop.add(timer, forMode: .default)
    }

    public func schedule(
        after date: SchedulerTimeType,
        interval: SchedulerTimeType.Stride,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let timer = ScheduledTimer(
            fire: date.date,
            interval: interval.timeInterval,
            repeats: true,
            block: { _ in action() }
        )
        timer.tolerance = tolerance.timeInterval
        runLoop.add(timer, forMode: .default)
        return AnyCancellable { timer.invalidate() }
    }

    public var now: SchedulerTimeType {
        return .init(Date())
    }

    public var minimumTolerance: SchedulerTimeType.Stride {
        return .init(0)
    }
}

extension RunLoop.OCombine.SchedulerTimeType {
    public func distance(to other: RunLoop.OCombine.SchedulerTimeType) -> Stride {
        let absoluteSelf = date.timeIntervalSinceReferenceDate
        let absoluteOther = other.date.timeIntervalSinceReferenceDate
        return Stride(absoluteSelf.distance(to: absoluteOther))
    }

    public func advanced(by value: Stride) -> RunLoop.OCombine.SchedulerTimeType {
        return RunLoop.OCombine.SchedulerTimeType(date + value.magnitude)
    }
}

#if !canImport(Combine)
    extension RunLoop: OpenCombine.Scheduler {

        public typealias SchedulerOptions = OCombine.SchedulerOptions

        public typealias SchedulerTimeType = OCombine.SchedulerTimeType

        public func schedule(options: SchedulerOptions?, _ action: @escaping () -> Void) {
            ocombine.schedule(options: options, action)
        }

        public func schedule(
            after date: SchedulerTimeType,
            tolerance: SchedulerTimeType.Stride,
            options: SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            ocombine.schedule(after: date, tolerance: tolerance, options: options, action)
        }

        public func schedule(
            after date: SchedulerTimeType,
            interval: SchedulerTimeType.Stride,
            tolerance: SchedulerTimeType.Stride,
            options: SchedulerOptions?,
            _ action: @escaping () -> Void
        ) -> any Cancellable {
            return ocombine.schedule(
                after: date,
                interval: interval,
                tolerance: tolerance,
                options: options,
                action
            )
        }

        public var now: SchedulerTimeType {
            return ocombine.now
        }

        public var minimumTolerance: SchedulerTimeType.Stride {
            return ocombine.minimumTolerance
        }
    }
#endif
