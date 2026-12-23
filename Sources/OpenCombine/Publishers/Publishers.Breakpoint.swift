#if !WASI

    #if canImport(OpenCombine_Helpers_Shims)
        import OpenCombine_Helpers_Shims
    #endif

    extension Publisher {

        public func breakpoint(
            receiveSubscription: ((any Subscription) -> Bool)? = nil,
            receiveOutput: ((Output) -> Bool)? = nil,
            receiveCompletion: ((Subscribers.Completion<Failure>) -> Bool)? = nil
        ) -> Publishers.Breakpoint<Self> {
            return .init(
                upstream: self,
                receiveSubscription: receiveSubscription,
                receiveOutput: receiveOutput,
                receiveCompletion: receiveCompletion
            )
        }

        public func breakpointOnError() -> Publishers.Breakpoint<Self> {
            return breakpoint(receiveCompletion: { completion in
                switch completion {
                case .finished:
                    return false

                case .failure:
                    return true
                }
            })
        }
    }

    extension Publishers {

        public struct Breakpoint<Upstream: Publisher>: Publisher {
            public let upstream: Upstream

            public let receiveSubscription: ((any Subscription) -> Bool)?

            public let receiveOutput: ((Upstream.Output) -> Bool)?

            public let receiveCompletion: ((Subscribers.Completion<Upstream.Failure>) -> Bool)?

            public init(
                upstream: Upstream,
                receiveSubscription: ((any Subscription) -> Bool)? = nil,
                receiveOutput: ((Upstream.Output) -> Bool)? = nil,
                receiveCompletion: ((Subscribers.Completion<Failure>) -> Bool)? = nil
            ) {
                self.upstream = upstream
                self.receiveSubscription = receiveSubscription
                self.receiveOutput = receiveOutput
                self.receiveCompletion = receiveCompletion
            }
        }
    }

    extension Publishers.Breakpoint {
        public typealias Output = Upstream.Output

        public typealias Failure = Upstream.Failure

        public func receive<Downstream: Subscriber>(subscriber: Downstream)
        where
            Upstream.Failure == Downstream.Failure,
            Upstream.Output == Downstream.Input
        {
            upstream.subscribe(Inner(self, downstream: subscriber))
        }
    }

#endif
