extension Publishers {

    public struct TryAllSatisfy<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Upstream.Output) throws -> Bool

        public init(
            upstream: Upstream,
            predicate: @escaping (Upstream.Output) throws -> Bool
        ) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.TryAllSatisfy {
    public typealias Output = Bool

    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Downstream.Failure == any Swift.Error, Downstream.Input == Bool {
        upstream.subscribe(Inner(downstream: subscriber, predicate: predicate))
    }
}

extension Publishers.TryAllSatisfy {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output,
        Bool,
        Upstream.Failure,
        (Upstream.Output) throws -> Bool
    >
    where Downstream.Input == Output, Downstream.Failure == any Swift.Error {
        fileprivate init(
            downstream: Downstream,
            predicate: @escaping (Upstream.Output) throws -> Bool
        ) {
            super.init(downstream: downstream, initial: true, reduce: predicate)
        }

        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            do throws(any Swift.Error) {
                if try !reduce(newValue) {
                    result = false
                    return .finished
                }
            } catch {
                return .failure(error)
            }

            return .continue
        }

        override var description: String { return "TryAllSatisfy" }
    }
}
