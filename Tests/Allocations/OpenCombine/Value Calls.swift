#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Foundation
    import OpenCombine
    import Testing

    private struct Failed: Swift.Error, Swift.Codable {}

    private struct Silent<Input, Failure: Swift.Error>: OpenCombine::Subscriber {
        let combineIdentifier = CombineIdentifier()
        func receive(subscription: any OpenCombine::Subscription) {}
        func receive(_ input: Input) -> Subscribers.Demand { .none }
        func receive(completion: Subscribers.Completion<Failure>) {}
    }

    private struct Held: OpenCombine::Cancellable {
        func cancel() {}
    }

    private final class Identified: CustomCombineIdentifierConvertible {}

    private final class Observed: OpenCombine::ObservableObject {
        @OpenCombine::Published var value = 0
        var stored = OpenCombine::Published(initialValue: 0)
        var plain = 0
    }

    private struct Decoding: TopLevelDecoder {
        func decode<T: Swift.Decodable>(_ type: T.Type, from: Data) throws -> T { throw Failed() }
    }

    private struct Encoding: TopLevelEncoder {
        func encode<T: Swift.Encodable>(_ value: T) throws -> Data { Data() }
    }

    private struct Into: Swift.Encodable {
        let recording: Record<Swift.Int, Failed>.Recording
        func encode(to encoder: any Swift.Encoder) throws { try recording.encode(into: encoder) }
    }

    extension Allocations {
        @Testing::Test
        func `values are erased, stored and identified`() {
            let erased = Just(1).eraseToAnyPublisher()
            Self.record("AnyPublisher.description", expected: 0) { Benchmark.consume(erased.description) }
            Self.record("AnyPublisher.playgroundDescription", expected: 0) { Benchmark.consume(erased.playgroundDescription) }
            let silent = Silent<Swift.Int, Swift.Never>()
            let subject = PassthroughSubject<Swift.Int, Swift.Never>()
            Self.record("AnySubscriber.init(_: Subscriber)", expected: 0) { Benchmark.consume(AnySubscriber(silent)) }
            Self.record("AnySubscriber.init(_: Subject)", expected: 0) { Benchmark.consume(AnySubscriber(subject)) }
            Self.record("Publisher.subscribe(_: Subscriber)", expected: 0) { Just(1).subscribe(silent) }
            Self.record("Publisher.subscribe(_: Subject)", expected: 0) { Benchmark.consume(Just(1).subscribe(subject)) }
            let void = Silent<Swift.Void, Swift.Never>()
            Self.record("Subscriber.receive()", expected: 0) { Benchmark.consume(void.receive()) }
            let held = Held()
            Self.record("Cancellable.store(in: inout Cancellables)", expected: 0) {
                var all: [AnyCancellable] = []
                held.store(in: &all)
                Benchmark.consume(all.count)
            }
            Self.record("Cancellable.store(in: inout Set<AnyCancellable>)", expected: 0) {
                var all: Swift.Set<AnyCancellable> = []
                held.store(in: &all)
                Benchmark.consume(all.count)
            }
            let identified = Identified()
            Self.record("CombineIdentifier.init(_:)", expected: 0) { Benchmark.consume(CombineIdentifier(identified)) }
            Self.record("CustomCombineIdentifierConvertible.combineIdentifier", expected: 0) {
                Benchmark.consume(identified.combineIdentifier)
            }
            let observed = Observed()
            Self.record("ObservableObject.objectWillChange", expected: 0) { Benchmark.consume(observed.objectWillChange) }
            Self.record("Published.subscript(_enclosingInstance:wrapped:storage:)", expected: 0) {
                Benchmark.consume(
                    OpenCombine::Published<Swift.Int>[_enclosingInstance: observed, wrapped: \Observed.plain, storage: \Observed.stored]
                )
            }
        }

        @Testing::Test
        func `publishers are made from values`() {
            let numbers = PassthroughSubject<Swift.Int, Failed>()
            let data = PassthroughSubject<Data, Swift.Never>()
            let values = PassthroughSubject<Swift.Int, Swift.Never>()
            let optionals = PassthroughSubject<Swift.Int?, Swift.Never>()
            Self.record("Optional.OCombine.Publisher.init(_:)", expected: 0) {
                Benchmark.consume(Swift.Optional<Swift.Int>.OCombine.Publisher(Swift.Optional(1)))
            }
            Self.record("Result.OCombine.Publisher.init(_: Result)", expected: 0) {
                Benchmark.consume(Swift.Result<Swift.Int, Failed>.OCombine.Publisher(Swift.Result<Swift.Int, Failed>.success(1)))
            }
            Self.record("Result.OCombine.Publisher.init(_: Output)", expected: 0) {
                Benchmark.consume(Swift.Result<Swift.Int, Failed>.OCombine.Publisher(1))
            }
            Self.record("Publishers.Buffer.init(upstream:size:prefetch:whenFull:)", expected: 0) {
                Benchmark.consume(Publishers.Buffer(upstream: values, size: 1, prefetch: .keepFull, whenFull: .dropOldest))
            }
            Self.record("Publishers.ReplaceError.init(upstream:output:)", expected: 0) {
                Benchmark.consume(Publishers.ReplaceError(upstream: numbers, output: 0))
            }
            Self.record("Publishers.Decode.init(upstream:decoder:)", expected: 0) {
                Benchmark.consume(
                    Publishers.Decode<PassthroughSubject<Data, Swift.Never>, Swift.Int, Decoding>(upstream: data, decoder: Decoding())
                )
            }
            Self.record("Publisher.decode(type:decoder:)", expected: 0) {
                Benchmark.consume(data.decode(type: Swift.Int.self, decoder: Decoding()))
            }
            let decoding = data.decode(type: Swift.Int.self, decoder: Decoding())
            let decoded = Silent<Swift.Int, any Swift.Error>()
            Self.record("Publishers.Decode.receive(subscriber:)", expected: 0) { decoding.receive(subscriber: decoded) }
            Self.record("Publishers.Encode.init(upstream:encoder:)", expected: 0) {
                Benchmark.consume(Publishers.Encode(upstream: values, encoder: Encoding()))
            }
            Self.record("Publisher.encode(encoder:)", expected: 0) { Benchmark.consume(values.encode(encoder: Encoding())) }
            let encoding = values.encode(encoder: Encoding())
            let encoded = Silent<Data, any Swift.Error>()
            Self.record("Publishers.Encode.receive(subscriber:)", expected: 0) { encoding.receive(subscriber: encoded) }
            Self.record("Publisher.replaceNil(with:)", expected: 0) { Benchmark.consume(optionals.replaceNil(with: 0)) }
            let sequence = [Swift.Optional(1), nil].publisher
            Self.record("Publishers.Sequence.replaceNil(with:)", expected: 0) { Benchmark.consume(sequence.replaceNil(with: 0)) }
            let numbered = [1, 2].publisher
            Self.record(
                "Publishers.Sequence.output(at: Elements.Index) where Elements: RandomAccessCollection, Failure == Never",
                expected: 0
            ) { Benchmark.consume(numbered.output(at: 0)) }
            Self.record("Publishers.Sequence.output(in: Range<Elements.Index>) where Elements: RandomAccessCollection", expected: 0) {
                Benchmark.consume(numbered.output(in: 0..<1))
            }
            Self.record("Publishers.Sequence.count() where Elements: RandomAccessCollection", expected: 0) {
                Benchmark.consume(numbered.count())
            }
        }

        @Testing::Test
        func `nested publishers are switched`() {
            let failingOfFailing = PassthroughSubject<PassthroughSubject<Swift.Int, Failed>, Failed>()
            let steadyOfFailing = PassthroughSubject<PassthroughSubject<Swift.Int, Failed>, Swift.Never>()
            let steadyOfSteady = PassthroughSubject<PassthroughSubject<Swift.Int, Swift.Never>, Swift.Never>()
            let failingOfSteady = PassthroughSubject<PassthroughSubject<Swift.Int, Swift.Never>, Failed>()
            Self.record("Publisher.switchToLatest() where Output.Failure == Failure, Output: Publisher", expected: 0) {
                Benchmark.consume(failingOfFailing.switchToLatest())
            }
            Self.record("Publisher.switchToLatest() where Failure == Never, Output: Publisher", expected: 0) {
                Benchmark.consume(steadyOfFailing.switchToLatest())
            }
            Self.record("Publisher.switchToLatest() where Failure == Never, Output.Failure == Never, Output: Publisher", expected: 0) {
                Benchmark.consume(steadyOfSteady.switchToLatest())
            }
            Self.record("Publisher.switchToLatest() where Output.Failure == Never, Output: Publisher", expected: 0) {
                Benchmark.consume(failingOfSteady.switchToLatest())
            }
        }

        @Testing::Test
        func `records and demands are coded`() throws {
            Self.record("Record.init(recording:)", expected: 0) {
                Benchmark.consume(Record(recording: Record<Swift.Int, Failed>.Recording()))
            }
            Self.record("Record.Recording.receive(_:)", expected: 0) {
                var recording = Record<Swift.Int, Failed>.Recording()
                recording.receive(1)
                Benchmark.consume(recording.output.count)
            }
            Self.record("Record.Recording.receive(completion:)", expected: 0) {
                var recording = Record<Swift.Int, Failed>.Recording()
                recording.receive(completion: .finished)
                Benchmark.consume(recording.output.count)
            }
            let recording = Record<Swift.Int, Failed>.Recording(output: [1])
            let recorded = try JSONEncoder().encode(recording)
            Self.record("Record.Recording.encode(to:)", expected: 0) { Benchmark.consume(try? JSONEncoder().encode(recording)) }
            let into = Into(recording: recording)
            Self.record("Record.Recording.encode(into:)", expected: 0) { Benchmark.consume(try? JSONEncoder().encode(into)) }
            Self.record("Record.Recording.init(from:)", expected: 0) {
                Benchmark.consume(try? JSONDecoder().decode(Record<Swift.Int, Failed>.Recording.self, from: recorded))
            }
            let completion = Subscribers.Completion<Failed>.failure(Failed())
            let completed = try JSONEncoder().encode(completion)
            Self.record("Subscribers.Completion.encode(to:)", expected: 0) { Benchmark.consume(try? JSONEncoder().encode(completion)) }
            Self.record("Subscribers.Completion.init(from:)", expected: 0) {
                Benchmark.consume(try? JSONDecoder().decode(Subscribers.Completion<Failed>.self, from: completed))
            }
            let demand = Subscribers.Demand.max(1)
            let demanded = try JSONEncoder().encode(demand)
            Self.record("Subscribers.Demand.encode(to:)", expected: 0) { Benchmark.consume(try? JSONEncoder().encode(demand)) }
            Self.record("Subscribers.Demand.init(from:)", expected: 0) {
                Benchmark.consume(try? JSONDecoder().decode(Subscribers.Demand.self, from: demanded))
            }
        }

        @Testing::Test
        func `values are awaited`() async {
            let ready = Future<Swift.Int, Swift.Never> { $0(.success(1)) }
            await Self.record("Future.value where Failure == Never", expected: 0) { Benchmark.consume(await ready.value) }
            let failable = Future<Swift.Int, Failed> { $0(.success(1)) }
            await Self.record("Future.value", expected: 0) { Benchmark.consume(try? await failable.value) }
            await Self.record("AsyncPublisher.Iterator.next()", expected: 0) {
                var iterator = Empty<Swift.Int, Swift.Never>().values.makeAsyncIterator()
                Benchmark.consume(await iterator.next())
            }
            await Self.record("AsyncThrowingPublisher.Iterator.next()", expected: 0) {
                var iterator = Empty<Swift.Int, Failed>().values.makeAsyncIterator()
                Benchmark.consume(try? await iterator.next())
            }
        }
    }
#endif
