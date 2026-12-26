#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Foundation
    import OpenCombine
    import OpenCombineFoundation
    import Testing
    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    private struct Ignoring<Input, Failure: Swift.Error>: OpenCombine::Subscriber {
        let combineIdentifier = CombineIdentifier()
        func receive(subscription: any OpenCombine::Subscription) {}
        func receive(_ input: Input) -> Subscribers.Demand { .none }
        func receive(completion: Subscribers.Completion<Failure>) {}
    }

    extension Allocations {
        @Testing::Test
        func `a notification center publishes`() {
            let center = NotificationCenter()
            let name = Notification.Name("counted")
            let wrapper = NotificationCenter.OCombine(center)
            let publisher = wrapper.publisher(for: name, object: nil)
            let subscriber = Ignoring<Notification, Swift.Never>()
            Self.record("NotificationCenter.ocombine", expected: 0) { Benchmark.consume(center.ocombine) }
            Self.record("NotificationCenter.OCombine.init(_:)", expected: 0) { Benchmark.consume(NotificationCenter.OCombine(center)) }
            Self.record("NotificationCenter.OCombine.publisher(for:object:)", expected: 0) {
                Benchmark.consume(wrapper.publisher(for: name, object: nil))
            }
            Self.record("NotificationCenter.publisher(for:object:)", expected: 0) {
                Benchmark.consume(center.publisher(for: name, object: nil))
            }
            Self.record("NotificationCenter.OCombine.Publisher.init(center:name:object:)", expected: 0) {
                Benchmark.consume(NotificationCenter.OCombine.Publisher(center: center, name: name, object: nil))
            }
            Self.record("NotificationCenter.OCombine.Publisher.==(_:_:)", expected: 0) { Benchmark.consume(publisher == publisher) }
            Self.record("NotificationCenter.OCombine.Publisher.receive(subscriber:)", expected: 0) {
                publisher.receive(subscriber: subscriber)
            }
        }

        @Testing::Test
        func `a timer publishes`() {
            let publisher = Foundation::Timer.publish(every: 3600, tolerance: nil, on: .current, in: .default, options: nil)
            let subscriber = Ignoring<Date, Swift.Never>()
            Self.record("Timer.publish(every:tolerance:on:in:options:)", expected: 0) {
                Benchmark.consume(Foundation::Timer.publish(every: 3600, tolerance: nil, on: .current, in: .default, options: nil))
            }
            Self.record("Timer.OCombine.TimerPublisher.init(interval:tolerance:runLoop:mode:options:)", expected: 0) {
                Benchmark.consume(
                    Foundation::Timer.OCombine.TimerPublisher(interval: 3600, tolerance: nil, runLoop: .current, mode: .default, options: nil)
                )
            }
            Self.record("Timer.OCombine.TimerPublisher.receive(subscriber:)", expected: 0) {
                publisher.receive(subscriber: subscriber)
            }
            Self.record("Timer.OCombine.TimerPublisher.connect()", expected: 0) { publisher.connect().cancel() }
        }

        @Testing::Test
        func `a URL session publishes without a request being sent`() throws {
            let session = URLSession.shared
            let url = try #require(URL(string: "http://localhost:9"))
            let request = URLRequest(url: url)
            let wrapper = URLSession.OCombine(session)
            let publisher = wrapper.dataTaskPublisher(for: request)
            let subscriber = Ignoring<(data: Data, response: URLResponse), URLError>()
            Self.record("URLSession.ocombine", expected: 0) { Benchmark.consume(session.ocombine) }
            Self.record("URLSession.OCombine.init(_:)", expected: 0) { Benchmark.consume(URLSession.OCombine(session)) }
            Self.record("URLSession.dataTaskPublisher(for: URL)", expected: 0) { Benchmark.consume(session.dataTaskPublisher(for: url)) }
            Self.record("URLSession.OCombine.dataTaskPublisher(for: URL)", expected: 0) {
                Benchmark.consume(wrapper.dataTaskPublisher(for: url))
            }
            Self.record("URLSession.dataTaskPublisher(for: URLRequest)", expected: 0) {
                Benchmark.consume(session.dataTaskPublisher(for: request))
            }
            Self.record("URLSession.OCombine.dataTaskPublisher(for: URLRequest)", expected: 0) {
                Benchmark.consume(wrapper.dataTaskPublisher(for: request))
            }
            Self.record("URLSession.OCombine.DataTaskPublisher.init(request:session:)", expected: 0) {
                Benchmark.consume(URLSession.OCombine.DataTaskPublisher(request: request, session: session))
            }
            Self.record("URLSession.OCombine.DataTaskPublisher.receive(subscriber:)", expected: 0) {
                publisher.receive(subscriber: subscriber)
            }
        }
    }
#endif
