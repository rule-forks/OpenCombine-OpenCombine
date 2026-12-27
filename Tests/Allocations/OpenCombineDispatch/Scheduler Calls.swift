#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Dispatch
    import Foundation
    import OpenCombine
    import OpenCombineDispatch
    import Testing

    extension Allocations {
        @Testing::Test
        func `a dispatch time and a stride are made`() {
            let start = DispatchQueue.OCombine.SchedulerTimeType(.now())
            let later = DispatchQueue.OCombine.SchedulerTimeType(.now() + .seconds(60))
            var hasher = Swift.Hasher()
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.init(_:)", expected: 0) {
                Benchmark.consume(DispatchQueue.OCombine.SchedulerTimeType(.now()))
            }
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.distance(to:)", expected: 0) {
                Benchmark.consume(start.distance(to: later))
            }
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.advanced(by:)", expected: 0) {
                Benchmark.consume(start.advanced(by: .seconds(1)))
            }
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.hash(into:)", expected: 0) { start.hash(into: &hasher) }
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.Stride.init(_:)", expected: 0) {
                Benchmark.consume(DispatchQueue.OCombine.SchedulerTimeType.Stride(DispatchTimeInterval.seconds(1)))
            }
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.Stride.init(exactly:)", expected: 0) {
                Benchmark.consume(DispatchQueue.OCombine.SchedulerTimeType.Stride(exactly: 1))
            }
            Benchmark.consume(hasher.finalize())
        }

        @Testing::Test
        func `a queue schedules through its wrapper`() {
            let queue = DispatchQueue(label: "counted.wrapper")
            let wrapper = DispatchQueue.OCombine(queue)
            let date = DispatchQueue.OCombine.SchedulerTimeType(.now() + .seconds(3600))
            Self.record("DispatchQueue.ocombine", expected: 0) { Benchmark.consume(queue.ocombine) }
            Self.record("DispatchQueue.OCombine.init(_:)", expected: 0) { Benchmark.consume(DispatchQueue.OCombine(queue)) }
            Self.record("DispatchQueue.OCombine.now", expected: 0) { Benchmark.consume(wrapper.now) }
            Self.record("DispatchQueue.OCombine.minimumTolerance", expected: 0) { Benchmark.consume(wrapper.minimumTolerance) }
            Self.record("DispatchQueue.OCombine.schedule(options:_:)", expected: 0) { wrapper.schedule(options: nil) {} }
            Self.record("DispatchQueue.OCombine.schedule(after:tolerance:options:_:)", expected: 0) {
                wrapper.schedule(after: date, tolerance: .seconds(1), options: nil) {}
            }
            Self.record("DispatchQueue.OCombine.schedule(after:interval:tolerance:options:_:)", expected: 0) {
                wrapper.schedule(after: date, interval: .seconds(3600), tolerance: .seconds(1), options: nil) {}.cancel()
            }
        }

        @Testing::Test
        func `a queue schedules by itself`() {
            let queue = DispatchQueue(label: "counted.queue")
            let date = DispatchQueue.OCombine.SchedulerTimeType(.now() + .seconds(3600))
            Self.record("DispatchQueue.now", expected: 0) { Benchmark.consume(queue.now) }
            Self.record("DispatchQueue.minimumTolerance", expected: 0) { Benchmark.consume(queue.minimumTolerance) }
            Self.record("DispatchQueue.schedule(options:_:)", expected: 0) { queue.schedule(options: nil) {} }
            Self.record("DispatchQueue.schedule(after:tolerance:options:_:)", expected: 0) {
                queue.schedule(after: date, tolerance: .seconds(1), options: nil) {}
            }
            Self.record("DispatchQueue.schedule(after:interval:tolerance:options:_:)", expected: 0) {
                queue.schedule(after: date, interval: .seconds(3600), tolerance: .seconds(1), options: nil) {}.cancel()
            }
        }

        @Testing::Test
        func `a dispatch time is coded`() throws {
            let time = DispatchQueue.OCombine.SchedulerTimeType(.now())
            let encoded = try JSONEncoder().encode(time)
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.encode(to:)", expected: 0) {
                Benchmark.consume(try? JSONEncoder().encode(time))
            }
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.init(from:)", expected: 0) {
                Benchmark.consume(try? JSONDecoder().decode(DispatchQueue.OCombine.SchedulerTimeType.self, from: encoded))
            }
            Self.record("DispatchQueue.OCombine.SchedulerTimeType.Stride.init(__guessFromUnknown:)", expected: 0) {
                Benchmark.consume(DispatchQueue.OCombine.SchedulerTimeType.Stride(__guessFromUnknown: .seconds(1)))
            }
        }
    }
#endif
