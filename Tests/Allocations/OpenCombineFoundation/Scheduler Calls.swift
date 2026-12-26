#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Foundation
    import OpenCombine
    import OpenCombineFoundation
    import Testing
    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    extension Allocations {
        @Testing::Test
        func `a queue schedules through its wrapper and by itself`() {
            let scheduler = OperationQueue()
            let wrapper = OperationQueue.OCombine(scheduler)
            let start = OperationQueue.OCombine.SchedulerTimeType(Date(timeIntervalSinceNow: 3600))
            let later = OperationQueue.OCombine.SchedulerTimeType(Date(timeIntervalSinceNow: 7200))
            Self.record("OperationQueue.ocombine", expected: 0) { Benchmark.consume(scheduler.ocombine) }
            Self.record("OperationQueue.OCombine.init(_:)", expected: 0) { Benchmark.consume(OperationQueue.OCombine(scheduler)) }
            Self.record("OperationQueue.OCombine.SchedulerTimeType.init(_:)", expected: 0) {
                Benchmark.consume(OperationQueue.OCombine.SchedulerTimeType(Date(timeIntervalSince1970: 1)))
            }
            Self.record("OperationQueue.OCombine.SchedulerTimeType.distance(to:)", expected: 0) { Benchmark.consume(start.distance(to: later)) }
            Self.record("OperationQueue.OCombine.SchedulerTimeType.advanced(by:)", expected: 0) { Benchmark.consume(start.advanced(by: 1)) }
            Self.record("OperationQueue.OCombine.SchedulerTimeType.Stride.init(_:)", expected: 0) {
                Benchmark.consume(OperationQueue.OCombine.SchedulerTimeType.Stride(TimeInterval(1)))
            }
            Self.record("OperationQueue.OCombine.SchedulerTimeType.Stride.init(floatLiteral:)", expected: 0) {
                Benchmark.consume(OperationQueue.OCombine.SchedulerTimeType.Stride(floatLiteral: 1))
            }
            Self.record("OperationQueue.OCombine.SchedulerTimeType.Stride.init(integerLiteral:)", expected: 0) {
                Benchmark.consume(OperationQueue.OCombine.SchedulerTimeType.Stride(integerLiteral: 1))
            }
            Self.record("OperationQueue.OCombine.SchedulerTimeType.Stride.init(exactly:)", expected: 0) {
                Benchmark.consume(OperationQueue.OCombine.SchedulerTimeType.Stride(exactly: 1))
            }
            Self.record("OperationQueue.OCombine.now", expected: 0) { Benchmark.consume(wrapper.now) }
            Self.record("OperationQueue.OCombine.minimumTolerance", expected: 0) { Benchmark.consume(wrapper.minimumTolerance) }
            Self.record("OperationQueue.OCombine.schedule(options:_:)", expected: 0) { wrapper.schedule(options: nil) {} }
            Self.record("OperationQueue.OCombine.schedule(after:tolerance:options:_:)", expected: 0) {
                wrapper.schedule(after: start, tolerance: 1, options: nil) {}
            }
            Self.record("OperationQueue.OCombine.schedule(after:interval:tolerance:options:_:)", expected: 0) {
                wrapper.schedule(after: start, interval: 3600, tolerance: 1, options: nil) {}.cancel()
            }
            Self.record("OperationQueue.now", expected: 0) { Benchmark.consume(scheduler.now) }
            Self.record("OperationQueue.minimumTolerance", expected: 0) { Benchmark.consume(scheduler.minimumTolerance) }
            Self.record("OperationQueue.schedule(options:_:)", expected: 0) { scheduler.schedule(options: nil) {} }
            Self.record("OperationQueue.schedule(after:tolerance:options:_:)", expected: 0) {
                scheduler.schedule(after: .init(start.date), tolerance: 1, options: nil) {}
            }
            Self.record("OperationQueue.schedule(after:interval:tolerance:options:_:)", expected: 0) {
                scheduler.schedule(after: .init(start.date), interval: 3600, tolerance: 1, options: nil) {}.cancel()
            }
        }

        @Testing::Test
        func `a run loop schedules through its wrapper and by itself`() {
            let scheduler = RunLoop.current
            let wrapper = RunLoop.OCombine(scheduler)
            let start = RunLoop.OCombine.SchedulerTimeType(Date(timeIntervalSinceNow: 3600))
            let later = RunLoop.OCombine.SchedulerTimeType(Date(timeIntervalSinceNow: 7200))
            Self.record("RunLoop.ocombine", expected: 0) { Benchmark.consume(scheduler.ocombine) }
            Self.record("RunLoop.OCombine.init(_:)", expected: 0) { Benchmark.consume(RunLoop.OCombine(scheduler)) }
            Self.record("RunLoop.OCombine.SchedulerTimeType.init(_:)", expected: 0) {
                Benchmark.consume(RunLoop.OCombine.SchedulerTimeType(Date(timeIntervalSince1970: 1)))
            }
            Self.record("RunLoop.OCombine.SchedulerTimeType.distance(to:)", expected: 0) { Benchmark.consume(start.distance(to: later)) }
            Self.record("RunLoop.OCombine.SchedulerTimeType.advanced(by:)", expected: 0) { Benchmark.consume(start.advanced(by: 1)) }
            Self.record("RunLoop.OCombine.SchedulerTimeType.Stride.init(_:)", expected: 0) {
                Benchmark.consume(RunLoop.OCombine.SchedulerTimeType.Stride(TimeInterval(1)))
            }
            Self.record("RunLoop.OCombine.SchedulerTimeType.Stride.init(floatLiteral:)", expected: 0) {
                Benchmark.consume(RunLoop.OCombine.SchedulerTimeType.Stride(floatLiteral: 1))
            }
            Self.record("RunLoop.OCombine.SchedulerTimeType.Stride.init(integerLiteral:)", expected: 0) {
                Benchmark.consume(RunLoop.OCombine.SchedulerTimeType.Stride(integerLiteral: 1))
            }
            Self.record("RunLoop.OCombine.SchedulerTimeType.Stride.init(exactly:)", expected: 0) {
                Benchmark.consume(RunLoop.OCombine.SchedulerTimeType.Stride(exactly: 1))
            }
            Self.record("RunLoop.OCombine.now", expected: 0) { Benchmark.consume(wrapper.now) }
            Self.record("RunLoop.OCombine.minimumTolerance", expected: 0) { Benchmark.consume(wrapper.minimumTolerance) }
            Self.record("RunLoop.OCombine.schedule(options:_:)", expected: 0) { wrapper.schedule(options: nil) {} }
            Self.record("RunLoop.OCombine.schedule(after:tolerance:options:_:)", expected: 0) {
                wrapper.schedule(after: start, tolerance: 1, options: nil) {}
            }
            Self.record("RunLoop.OCombine.schedule(after:interval:tolerance:options:_:)", expected: 0) {
                wrapper.schedule(after: start, interval: 3600, tolerance: 1, options: nil) {}.cancel()
            }
            Self.record("RunLoop.now", expected: 0) { Benchmark.consume(scheduler.now) }
            Self.record("RunLoop.minimumTolerance", expected: 0) { Benchmark.consume(scheduler.minimumTolerance) }
            Self.record("RunLoop.schedule(options:_:)", expected: 0) { scheduler.schedule(options: nil) {} }
            Self.record("RunLoop.schedule(after:tolerance:options:_:)", expected: 0) {
                scheduler.schedule(after: .init(start.date), tolerance: 1, options: nil) {}
            }
            Self.record("RunLoop.schedule(after:interval:tolerance:options:_:)", expected: 0) {
                scheduler.schedule(after: .init(start.date), interval: 3600, tolerance: 1, options: nil) {}.cancel()
            }
        }
    }
#endif
