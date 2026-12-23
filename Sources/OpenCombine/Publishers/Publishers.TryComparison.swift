extension Publishers {

    public struct TryComparison<Upstream: Publisher>: Publisher {
        public let upstream: Upstream

        public let areInIncreasingOrder: (Upstream.Output, Upstream.Output) throws -> Bool

        public init(
            upstream: Upstream,
            areInIncreasingOrder:
                @escaping (Upstream.Output, Upstream.Output) throws -> Bool
        ) {
            self.upstream = upstream
            self.areInIncreasingOrder = areInIncreasingOrder
        }
    }
}

extension Publishers.TryComparison {
    public typealias Output = Upstream.Output

    public typealias Failure = Swift.Error

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Upstream.Output == Downstream.Input, Downstream.Failure == any Swift.Error {
        let inner = Inner(
            downstream: subscriber,
            areInIncreasingOrder: areInIncreasingOrder
        )
        upstream.subscribe(inner)
    }
}

extension Publishers.TryComparison {
    fileprivate final class Inner<Downstream: Subscriber>: ReduceProducer<
        Downstream,
        Upstream.Output,
        Upstream.Output,
        Upstream.Failure,
        (Upstream.Output, Upstream.Output) throws -> Bool
    >
    where Downstream.Input == Upstream.Output, Downstream.Failure == any Swift.Error {
        fileprivate init(
            downstream: Downstream,
            areInIncreasingOrder:
                @escaping (Upstream.Output, Upstream.Output) throws -> Bool
        ) {
            super.init(downstream: downstream, initial: nil, reduce: areInIncreasingOrder)
        }

        override func receive(
            newValue: Upstream.Output
        ) -> PartialCompletion<Void, Downstream.Failure> {
            do throws(any Swift.Error) {
                if let result = self.result {
                    if try reduce(result, newValue) {
                        self.result = newValue
                    }
                } else {
                    self.result = newValue
                }
                return .continue
            } catch {
                return .failure(error)
            }
        }

        override var description: String {
            return "TryComparison"
        }
    }
}
