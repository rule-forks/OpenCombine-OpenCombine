public import Foundation

extension Foundation.Timer {

    public static func publish(
        every interval: TimeInterval,
        tolerance _: TimeInterval? = nil,
        on runLoop: RunLoop,
        in mode: RunLoop.Mode,
        options: RunLoop.OCombine.SchedulerOptions? = nil
    ) -> OCombine.TimerPublisher {
        return .init(interval: interval, runLoop: runLoop, mode: mode, options: options)
    }

    public enum OCombine {}
}

#if !canImport(Combine)
    extension Foundation.Timer {

        public typealias TimerPublisher = OCombine.TimerPublisher
    }
#endif
