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

    private final class Idle: OpenCombine::Subscription {
        func request(_ demand: Subscribers.Demand) {}
        func cancel() {}
    }

    private final class Watching: _Introspection {}

    /// Keeps no action: a timeout on the immediate scheduler fires inside its own subscription and aborts.
    private struct Stalled: OpenCombine::Scheduler {
        var now: ImmediateScheduler.SchedulerTimeType { ImmediateScheduler.shared.now }
        var minimumTolerance: ImmediateScheduler.SchedulerTimeType.Stride { .zero }
        func schedule(options: Swift.Never?, _ action: @escaping () -> Swift.Void) {}
        func schedule(
            after date: ImmediateScheduler.SchedulerTimeType,
            tolerance: ImmediateScheduler.SchedulerTimeType.Stride,
            options: Swift.Never?,
            _ action: @escaping () -> Swift.Void
        ) {}
        func schedule(
            after date: ImmediateScheduler.SchedulerTimeType,
            interval: ImmediateScheduler.SchedulerTimeType.Stride,
            tolerance: ImmediateScheduler.SchedulerTimeType.Stride,
            options: Swift.Never?,
            _ action: @escaping () -> Swift.Void
        ) -> any OpenCombine::Cancellable { AnyCancellable {} }
    }

    private final class Box {
        var value = 0
    }

    extension Allocations {
        private static func delivery<P: OpenCombine::Publisher>(_ call: Swift.String, _ publisher: P) {
            let subscriber = Ignoring<P.Output, P.Failure>()
            Self.record(call, expected: 0) { publisher.receive(subscriber: subscriber) }
        }

        @Testing::Test
        func `each subject publisher delivers`() {
            let values = PassthroughSubject<Swift.Int, Swift.Never>()
            let failing = PassthroughSubject<Swift.Int, Refused>()
            Self.delivery("Publishers.AllSatisfy.receive(subscriber:)", values.allSatisfy { _ in true })
            Self.delivery("Publishers.AssertNoFailure.receive(subscriber:)", failing.assertNoFailure())
            Self.delivery("Publishers.Buffer.receive(subscriber:)", values.buffer(size: 1, prefetch: .keepFull, whenFull: .dropOldest))
            Self.delivery("Publishers.Catch.receive(subscriber:)", failing.catch { _ in values })
            Self.delivery("Publishers.CollectByCount.receive(subscriber:)", values.collect(2))
            Self.delivery("Publishers.Collect.receive(subscriber:)", values.collect())
            Self.delivery("Publishers.CompactMap.receive(subscriber:)", values.compactMap { Swift.Optional($0) })
            Self.delivery("Publishers.Contains.receive(subscriber:)", values.contains(1))
            Self.delivery("Publishers.ContainsWhere.receive(subscriber:)", values.contains { _ in true })
            Self.delivery("Publishers.Count.receive(subscriber:)", values.count())
            Self.delivery("Publishers.Debounce.receive(subscriber:)", values.debounce(for: .seconds(1), scheduler: ImmediateScheduler.shared))
            Self.delivery("Publishers.IgnoreOutput.receive(subscriber:)", values.ignoreOutput())
            Self.delivery("Publishers.MakeConnectable.receive(subscriber:)", values.makeConnectable())
            Self.delivery("Publishers.Autoconnect.receive(subscriber:)", values.makeConnectable().autoconnect())
            Self.delivery("Publishers.MeasureInterval.receive(subscriber:)", values.measureInterval(using: ImmediateScheduler.shared))
            Self.delivery("Publishers.PrefixUntilOutput.receive(subscriber:)", values.prefix(untilOutputFrom: values))
            Self.delivery("Publishers.ReplaceError.receive(subscriber:)", failing.replaceError(with: 0))
            Self.delivery("Publishers.Retry.receive(subscriber:)", failing.retry(1))
            Self.delivery("Publishers.SetFailureType.receive(subscriber:)", values.setFailureType(to: Refused.self))
            Self.delivery("Publishers.Share.receive(subscriber:)", values.share())
            Self.delivery("Publishers.SwitchToLatest.receive(subscriber:)", PassthroughSubject<Just<Swift.Int>, Swift.Never>().switchToLatest())
            Self.delivery("Publishers.Timeout.receive(subscriber:)", values.timeout(.seconds(1), scheduler: Stalled()))
            Self.delivery("Publishers.Zip.receive(subscriber:)", values.zip(values))
            Self.delivery("Publishers.Zip3.receive(subscriber:)", values.zip(values, values))
            Self.delivery("Publishers.Zip4.receive(subscriber:)", values.zip(values, values, values))
        }

        @Testing::Test
        func `each throwing publisher delivers`() {
            let values = PassthroughSubject<Swift.Int, Swift.Never>()
            let failing = PassthroughSubject<Swift.Int, Refused>()
            Self.delivery("Publishers.TryAllSatisfy.receive(subscriber:)", values.tryAllSatisfy { _ in true })
            Self.delivery("Publishers.TryCatch.receive(subscriber:)", failing.tryCatch { _ in failing })
            Self.delivery("Publishers.TryCompactMap.receive(subscriber:)", values.tryCompactMap { Swift.Optional($0) })
            Self.delivery("Publishers.TryComparison.receive(subscriber:)", values.tryMin { $0 < $1 })
            Self.delivery("Publishers.TryContainsWhere.receive(subscriber:)", values.tryContains { _ in true })
            Self.delivery("Publishers.TryDropWhile.receive(subscriber:)", values.tryDrop { _ in true })
            Self.delivery("Publishers.TryFilter.receive(subscriber:)", values.tryFilter { _ in true })
            Self.delivery("Publishers.TryLastWhere.receive(subscriber:)", values.tryLast { _ in true })
            Self.delivery("Publishers.TryMap.receive(subscriber:)", values.tryMap { $0 })
            Self.delivery("Publishers.TryPrefixWhile.receive(subscriber:)", values.tryPrefix { _ in true })
            Self.delivery("Publishers.TryReduce.receive(subscriber:)", values.tryReduce(0) { $0 + $1 })
            Self.delivery("Publishers.TryRemoveDuplicates.receive(subscriber:)", values.tryRemoveDuplicates { $0 == $1 })
            Self.delivery("Publishers.TryScan.receive(subscriber:)", values.tryScan(0) { $0 + $1 })
        }

        @Testing::Test
        func `each source publisher delivers`() {
            var published = Published(initialValue: 0)
            Self.delivery("AnyPublisher.receive(subscriber:)", Just(1).eraseToAnyPublisher())
            Self.delivery("Just.receive(subscriber:)", Just(1))
            Self.delivery("ObservableObjectPublisher.receive(subscriber:)", ObservableObjectPublisher())
            Self.delivery("Published.Publisher.receive(subscriber:)", published.projectedValue)
        }

        @Testing::Test
        func `a subscription reaches each subscriber`() {
            let subscription = Idle()
            let ignoring = AnySubscriber(Ignoring<Swift.Int, Swift.Never>())
            Self.record("AnySubscriber.receive(subscription:)", expected: 0) { ignoring.receive(subscription: subscription) }
            let current = CurrentValueSubject<Swift.Int, Swift.Never>(0)
            Self.record("CurrentValueSubject.send(subscription:)", expected: 0) { current.send(subscription: subscription) }
            let passing = PassthroughSubject<Swift.Int, Swift.Never>()
            Self.record("PassthroughSubject.send(subscription:)", expected: 0) { passing.send(subscription: subscription) }
            let box = Box()
            let assign = Subscribers.Assign(object: box, keyPath: \Box.value)
            Self.record("Subscribers.Assign.receive(subscription:)", expected: 0) { assign.receive(subscription: subscription) }
            let sink = Subscribers.Sink<Swift.Int, Swift.Never>(receiveCompletion: { _ in }, receiveValue: { _ in })
            Self.record("Subscribers.Sink.receive(subscription:)", expected: 0) { sink.receive(subscription: subscription) }
        }

        @Testing::Test
        func `an introspection that does nothing is told each step`() {
            let watching = Watching()
            let publisher = Just(1)
            let subscriber = Ignoring<Swift.Int, Swift.Never>()
            let subscription = Idle()
            Self.record("_Introspection.willReceive(publisher:subscriber:)", expected: 0) {
                watching.willReceive(publisher: publisher, subscriber: subscriber)
            }
            Self.record("_Introspection.didReceive(publisher:subscriber:)", expected: 0) {
                watching.didReceive(publisher: publisher, subscriber: subscriber)
            }
            Self.record("_Introspection.willReceive(subscriber:subscription:)", expected: 0) {
                watching.willReceive(subscriber: subscriber, subscription: subscription)
            }
            Self.record("_Introspection.didReceive(subscriber:subscription:)", expected: 0) {
                watching.didReceive(subscriber: subscriber, subscription: subscription)
            }
            Self.record("_Introspection.willReceive(subscriber:input:)", expected: 0) {
                watching.willReceive(subscriber: subscriber, input: 1)
            }
            Self.record("_Introspection.didReceive(subscriber:input:resultingDemand:)", expected: 0) {
                watching.didReceive(subscriber: subscriber, input: 1, resultingDemand: .none)
            }
            Self.record("_Introspection.willReceive(subscriber:completion:)", expected: 0) {
                watching.willReceive(subscriber: subscriber, completion: .finished)
            }
            Self.record("_Introspection.didReceive(subscriber:completion:)", expected: 0) {
                watching.didReceive(subscriber: subscriber, completion: .finished)
            }
            Self.record("_Introspection.willRequest(subscription:_:)", expected: 0) {
                watching.willRequest(subscription: subscription, .unlimited)
            }
            Self.record("_Introspection.didRequest(subscription:_:)", expected: 0) {
                watching.didRequest(subscription: subscription, .unlimited)
            }
            Self.record("_Introspection.willCancel(subscription:)", expected: 0) { watching.willCancel(subscription: subscription) }
            Self.record("_Introspection.didCancel(subscription:)", expected: 0) { watching.didCancel(subscription: subscription) }
            Self.record("_Introspection.enable()", expected: 0) { watching.enable() }
            Self.record("_Introspection.isEnabled", expected: 0) { Benchmark.consume(watching.isEnabled) }
            Self.record("_Introspection.disable()", expected: 0) { watching.disable() }
        }
    }
#endif
