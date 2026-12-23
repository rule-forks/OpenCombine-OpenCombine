#if !WASI
    #if canImport(OpenCombine_Helpers_Shims)
        import OpenCombine_Helpers_Shims
    #endif

    extension Publishers.Breakpoint {
        struct Inner<Downstream: Subscriber>: Subscriber,
            CustomStringConvertible,
            CustomReflectable,
            CustomPlaygroundDisplayConvertible
        where Downstream.Input == Upstream.Output, Downstream.Failure == Upstream.Failure {
            private let downstream: Downstream
            private let breakpoint: Publishers.Breakpoint<Upstream>

            let combineIdentifier = CombineIdentifier()

            init(
                _ breakpoint: Publishers.Breakpoint<Upstream>,
                downstream: Downstream
            ) {
                self.downstream = downstream
                self.breakpoint = breakpoint
            }
        }
    }

    extension Publishers.Breakpoint.Inner {
        typealias Input = Upstream.Output

        typealias Failure = Upstream.Failure

        func receive(subscription: any Subscription) {
            if breakpoint.receiveSubscription?(subscription) == true {
                __stopInDebugger()
            }
            downstream.receive(subscription: subscription)
        }

        func receive(_ input: Upstream.Output) -> Subscribers.Demand {
            if breakpoint.receiveOutput?(input) == true {
                __stopInDebugger()
            }
            return downstream.receive(input)
        }

        func receive(completion: Subscribers.Completion<Upstream.Failure>) {
            if breakpoint.receiveCompletion?(completion) == true {
                __stopInDebugger()
            }
            downstream.receive(completion: completion)
        }

        var description: String { return "Breakpoint" }

        var customMirror: Mirror {
            return Mirror(self, children: EmptyCollection())
        }

        var playgroundDescription: Any { return description }
    }
#endif
