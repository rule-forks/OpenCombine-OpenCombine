extension Publishers {

    public struct TryFirstWhere<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let predicate: (Output) throws -> Bool

        public init(upstream: Upstream, predicate: @escaping (Output) throws -> Bool) {
            self.upstream = upstream
            self.predicate = predicate
        }
    }
}

extension Publishers.TryFirstWhere {
    public typealias Output = Upstream.Output

    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where any Failure == Downstream.Failure, Output == Downstream.Input {
        upstream.subscribe(Inner(downstream: subscriber, predicate: predicate))
    }
}

extension Publishers.TryFirstWhere {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Output,
        Output,
        Upstream.Failure,
        (Output) throws -> Bool
    >
    where Upstream.Output == Downstream.Input, Downstream.Failure == any Swift.Error {
        fileprivate init(
            downstream: Downstream,
            predicate: @escaping (Output) throws -> Bool
        ) {
            super.init(downstream: downstream, initial: nil, reduce: predicate)
        }

        override func receive(
            newValue: Output
        ) -> PartialCompletion<Void, any Swift.Error> {
            do throws(any Swift.Error) {
                guard try reduce(newValue) else {
                    return .continue
                }
                result = newValue
                return .finished
            } catch {
                return .failure(error)
            }
        }

        override var description: String { return "TryFirstWhere" }
    }
}
