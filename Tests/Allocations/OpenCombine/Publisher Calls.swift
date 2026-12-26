#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import OpenCombine
    import Testing

    private struct Refused: Swift.Error {}

    private struct Ignoring<Input, Failure: Swift.Error>: OpenCombine::Subscriber {
        let combineIdentifier = CombineIdentifier()
        func receive(subscription: any OpenCombine::Subscription) {}
        func receive(_ input: Input) -> Subscribers.Demand { .none }
        func receive(completion: Subscribers.Completion<Failure>) {}
    }

    private struct Pair {
        var first = 0
        var second = 0
        var third = 0
    }

    private final class Box {
        var value = 0
    }

    extension Allocations {
        private static func subscribing<P: OpenCombine::Publisher>(_ call: Swift.String, _ publisher: P) {
            let subscriber = Ignoring<P.Output, P.Failure>()
            Self.record(call, expected: 0) { publisher.receive(subscriber: subscriber) }
        }

        @Testing::Test
        func `each remaining publisher delivers`() {
            let values = PassthroughSubject<Swift.Int, Swift.Never>()
            let pairs = PassthroughSubject<Pair, Swift.Never>()
            let scheduler = ImmediateScheduler.shared
            Self.subscribing("Publishers.Concatenate.receive(subscriber:)", values.append(values))
            Self.subscribing("Publishers.Delay.receive(subscriber:)", values.delay(for: .seconds(1), scheduler: scheduler))
            Self.subscribing("Publishers.DropUntilOutput.receive(subscriber:)", values.drop(untilOutputFrom: values))
            Self.subscribing("Publishers.FlatMap.receive(subscriber:)", values.flatMap { Just($0) })
            Self.subscribing("Publishers.MapKeyPath.receive(subscriber:)", pairs.map(\.first))
            Self.subscribing("Publishers.MapKeyPath2.receive(subscriber:)", pairs.map(\.first, \.second))
            Self.subscribing("Publishers.MapKeyPath3.receive(subscriber:)", pairs.map(\.first, \.second, \.third))
            Self.subscribing("Publishers.Multicast.receive(subscriber:)", values.multicast(subject: PassthroughSubject()))
            Self.subscribing("Publishers.Output.receive(subscriber:)", values.output(in: 0..<1))
            Self.subscribing("Publishers.ReceiveOn.receive(subscriber:)", values.receive(on: scheduler))
            Self.subscribing("Publishers.ReplaceEmpty.receive(subscriber:)", values.replaceEmpty(with: 0))
            Self.subscribing("Publishers.SubscribeOn.receive(subscriber:)", values.subscribe(on: scheduler))
            Self.subscribing("Publishers.Throttle.receive(subscriber:)", values.throttle(for: .seconds(1), scheduler: scheduler, latest: true))
            Self.subscribing("Publishers.TryFirstWhere.receive(subscriber:)", values.tryFirst { _ in true })
            Self.subscribing("Optional.OCombine.Publisher.receive(subscriber:)", Swift.Optional(1).ocombine.publisher)
            let multicast = values.multicast(subject: PassthroughSubject())
            Self.record("Publishers.Multicast.connect()", expected: 0) { Benchmark.consume(multicast.connect()) }
            Self.record("Publisher.map(_: KeyPath<Output, Result>)", expected: 0) { Benchmark.consume(pairs.map(\.first)) }
            Self.record("Publisher.map(_:_:)", expected: 0) { Benchmark.consume(pairs.map(\.first, \.second)) }
            Self.record("Publisher.map(_:_:_:)", expected: 0) { Benchmark.consume(pairs.map(\.first, \.second, \.third)) }
        }

        @Testing::Test
        func `an assignment is made and ended`() {
            let box = Box()
            let assign = Subscribers.Assign(object: box, keyPath: \Box.value)
            Self.record("Subscribers.Assign.description", expected: 0) { Benchmark.consume(assign.description) }
            Self.record("Subscribers.Assign.playgroundDescription", expected: 0) { Benchmark.consume(assign.playgroundDescription) }
            Self.record("Subscribers.Assign.customMirror", expected: 0) { Benchmark.consume(assign.customMirror) }
            Self.record("Subscribers.Assign.receive(_:)", expected: 0) { Benchmark.consume(assign.receive(1)) }
            Self.record("Subscribers.Assign.receive(completion:)", expected: 0) { assign.receive(completion: .finished) }
            Self.record("Subscribers.Assign.cancel()", expected: 0) { assign.cancel() }
        }

        @Testing::Test
        func `a published value and a stride`() {
            var published = Published(initialValue: 0)
            Self.record("Published.projectedValue", expected: 0) { Benchmark.consume(published.projectedValue) }
            var assigned = Published(initialValue: 0)
            var target = assigned.projectedValue
            Self.record("Publisher.assign(to:)", expected: 0) { Just(1).assign(to: &target) }
            Self.record("ImmediateScheduler.SchedulerTimeType.Stride.init(exactly:)", expected: 0) {
                Benchmark.consume(ImmediateScheduler.SchedulerTimeType.Stride(exactly: 1))
            }
        }
    }
#endif
