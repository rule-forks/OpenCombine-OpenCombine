#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import OpenCombine
    import Testing

    private struct Refused: Swift.Error {}

    private final class Box {
        var value = 0
    }

    extension Allocations {
        @Testing::Test
        func `an operator that takes a publisher or a scheduler`() {
            let values = PassthroughSubject<Swift.Int, Swift.Never>()
            let nested = PassthroughSubject<Just<Swift.Int>, Swift.Never>()
            let connectable = values.makeConnectable()
            Self.record("Publisher.append(_: Suffix)", expected: 0) { Benchmark.consume(values.append(values)) }
            Self.record("Publisher.`catch`(_:)", expected: 0) { Benchmark.consume(values.catch { _ in values }) }
            Self.record("Publisher.tryCatch(_:)", expected: 0) { Benchmark.consume(values.tryCatch { _ in values }) }
            Self.record("ConnectablePublisher.autoconnect()", expected: 0) { Benchmark.consume(connectable.autoconnect()) }
            Self.record("Publishers.Autoconnect.init(upstream:)", expected: 0) {
                Benchmark.consume(Publishers.Autoconnect(upstream: connectable))
            }
            Self.record("Publishers.SwitchToLatest.init(upstream:)", expected: 0) {
                Benchmark.consume(
                    Publishers.SwitchToLatest<Just<Swift.Int>, PassthroughSubject<Just<Swift.Int>, Swift.Never>>(upstream: nested)
                )
            }
            Self.record("Publisher.debounce(for:scheduler:options:)", expected: 0) {
                Benchmark.consume(values.debounce(for: .seconds(1), scheduler: ImmediateScheduler.shared))
            }
            Self.record("Publisher.delay(for:tolerance:scheduler:options:)", expected: 0) {
                Benchmark.consume(values.delay(for: .seconds(1), scheduler: ImmediateScheduler.shared))
            }
            Self.record("Publisher.timeout(_:scheduler:options:customError:)", expected: 0) {
                Benchmark.consume(values.timeout(.seconds(1), scheduler: ImmediateScheduler.shared))
            }
            Self.record("Publisher.throttle(for:scheduler:latest:)", expected: 0) {
                Benchmark.consume(values.throttle(for: .seconds(1), scheduler: ImmediateScheduler.shared, latest: true))
            }
            Self.record("Publishers.Debounce.init(upstream:dueTime:scheduler:options:)", expected: 0) {
                Benchmark.consume(
                    Publishers.Debounce(upstream: values, dueTime: .seconds(1), scheduler: ImmediateScheduler.shared, options: nil)
                )
            }
            Self.record("Publishers.Delay.init(upstream:interval:tolerance:scheduler:options:)", expected: 0) {
                Benchmark.consume(
                    Publishers.Delay(
                        upstream: values,
                        interval: .seconds(1),
                        tolerance: .seconds(1),
                        scheduler: ImmediateScheduler.shared,
                        options: nil
                    )
                )
            }
            Self.record("Publishers.Throttle.init(upstream:interval:scheduler:latest:)", expected: 0) {
                Benchmark.consume(
                    Publishers.Throttle(upstream: values, interval: .seconds(1), scheduler: ImmediateScheduler.shared, latest: true)
                )
            }
            Self.record("Publishers.Timeout.init(upstream:interval:scheduler:options:customError:)", expected: 0) {
                Benchmark.consume(
                    Publishers.Timeout(
                        upstream: values,
                        interval: .seconds(1),
                        scheduler: ImmediateScheduler.shared,
                        options: nil,
                        customError: nil
                    )
                )
            }
            Self.record("Publishers.ReceiveOn.init(upstream:scheduler:options:)", expected: 0) {
                Benchmark.consume(Publishers.ReceiveOn(upstream: values, scheduler: ImmediateScheduler.shared, options: nil))
            }
            Self.record("Publishers.SubscribeOn.init(upstream:scheduler:options:)", expected: 0) {
                Benchmark.consume(Publishers.SubscribeOn(upstream: values, scheduler: ImmediateScheduler.shared, options: nil))
            }
        }

        @Testing::Test
        func `an immediate scheduler runs what it is given`() {
            let scheduler = ImmediateScheduler.shared
            Self.record("ImmediateScheduler.schedule(options:_:)", expected: 0) { scheduler.schedule(options: nil) {} }
            Self.record("ImmediateScheduler.schedule(after:tolerance:options:_:)", expected: 0) {
                scheduler.schedule(after: scheduler.now, tolerance: scheduler.minimumTolerance, options: nil) {}
            }
            Self.record("ImmediateScheduler.schedule(after:interval:tolerance:options:_:)", expected: 0) {
                Benchmark.consume(
                    scheduler.schedule(
                        after: scheduler.now,
                        interval: .seconds(1),
                        tolerance: scheduler.minimumTolerance,
                        options: nil
                    ) {}
                )
            }
        }

        @Testing::Test
        func `a value of its own for each remaining publisher`() {
            let values = PassthroughSubject<Swift.Int, Swift.Never>()
            let box = Box()
            let some = Swift.Optional(1).ocombine.publisher
            Self.record("Optional.OCombine.Publisher.contains(_:)", expected: 0) { Benchmark.consume(some.contains(1)) }
            Self.record("Optional.OCombine.Publisher.replaceEmpty(with:)", expected: 0) { Benchmark.consume(some.replaceEmpty(with: 0)) }
            Self.record("Optional.OCombine.Publisher.replaceError(with:)", expected: 0) { Benchmark.consume(some.replaceError(with: 0)) }
            Self.record("Optional.OCombine.Publisher.output(in:)", expected: 0) { Benchmark.consume(some.output(in: 0..<1)) }
            Self.record("Just.output(in:)", expected: 0) { Benchmark.consume(Just(1).output(in: 0..<1)) }
            Self.record("Publisher.output(in:)", expected: 0) { Benchmark.consume(values.output(in: 0..<1)) }
            let success = Swift.Result<Swift.Int, Refused>.OCombine.Publisher(1)
            Self.record("Result.OCombine.Publisher.contains(_:)", expected: 0) { Benchmark.consume(success.contains(1)) }
            Self.record("Result.OCombine.Publisher.replaceEmpty(with:)", expected: 0) { Benchmark.consume(success.replaceEmpty(with: 0)) }
            Self.record("Result.OCombine.Publisher.replaceError(with:)", expected: 0) { Benchmark.consume(success.replaceError(with: 0)) }
            Self.record("Publishers.ReplaceEmpty.init(upstream:output:)", expected: 0) {
                Benchmark.consume(Publishers.ReplaceEmpty(upstream: values, output: 0))
            }
            Self.record("Publishers.Output.init(upstream:range:)", expected: 0) {
                Benchmark.consume(Publishers.Output(upstream: values, range: 0..<1))
            }
            Self.record("Subscribers.Assign.init(object:keyPath:)", expected: 0) {
                Benchmark.consume(Subscribers.Assign(object: box, keyPath: \Box.value))
            }
            Self.record("Publisher.assign(to:on:)", expected: 0) { Benchmark.consume(values.assign(to: \Box.value, on: box)) }
            Self.record("Subject.send()", expected: 0) { PassthroughSubject<Swift.Void, Swift.Never>().send() }
        }
    }
#endif
