#if swift(>=5.1)
    internal import Ownership

    @available(swift, introduced: 5.1)
    extension Published {
        public struct Publisher: OpenCombine.Publisher {
            let subject: PublishedSubject<Value>

            init(_ output: Output) {
                subject = .init(output)
            }
        }
    }

    @available(swift, introduced: 5.1)
    extension Published.Publisher {
        public typealias Output = Value

        public typealias Failure = Never

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where Downstream.Input == Value, Downstream.Failure == Never {
            subject.subscribe(subscriber)
        }
    }
#endif
