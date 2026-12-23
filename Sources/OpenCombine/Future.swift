#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

@safe
public final class Future<Output, Failure: Swift.Error>: Publisher {

    private let lock = unsafe UnfairLock.allocate()

    private var downstreams = ConduitList<Output, Failure>.empty

    private var result: Result<Output, Failure>?

    public init(
        _ attemptToFulfill: @escaping (@escaping Promise) -> Void
    ) {
        attemptToFulfill(self.promise)
    }

    deinit {
        unsafe lock.deallocate()
    }
}

extension Future {

    @safe
    private final class Conduit<Downstream: Subscriber>: ConduitBase<Output, Failure>,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible
    where Downstream.Input == Output, Downstream.Failure == Failure {
        private enum State {
            case active(Downstream, hasAnyDemand: Bool)
            case terminal

            var downstream: Downstream? {
                switch self {
                case .active(let downstream, hasAnyDemand: _):
                    return downstream

                case .terminal:
                    return nil
                }
            }

            var hasAnyDemand: Bool {
                switch self {
                case .active(_, let hasAnyDemand):
                    return hasAnyDemand

                case .terminal:
                    return false
                }
            }
        }

        private var parent: Future?

        private var state: State

        private var lock = unsafe UnfairLock.allocate()

        private var downstreamLock = unsafe UnfairRecursiveLock.allocate()

        fileprivate init(parent: Future, downstream: Downstream) {
            self.parent = parent
            self.state = .active(downstream, hasAnyDemand: false)
        }

        deinit {
            unsafe lock.deallocate()
            unsafe downstreamLock.deallocate()
        }

        fileprivate func lockedFulfill(
            downstream: Downstream,
            result: Result<Output, Failure>
        ) {
            switch result {
            case .success(let output):
                _ = downstream.receive(output)
                downstream.receive(completion: .finished)

            case .failure(let error):
                downstream.receive(completion: .failure(error))
            }
        }

        fileprivate func fulfill(_ result: Result<Output, Failure>) {
            unsafe lock.lock()
            guard case .active(let downstream, let hasAnyDemand) = state else {
                unsafe lock.unlock()
                return
            }
            if case .success = result, !hasAnyDemand {
                unsafe lock.unlock()
                return
            }

            state = .terminal
            unsafe lock.unlock()
            unsafe downstreamLock.lock()
            lockedFulfill(downstream: downstream, result: result)
            unsafe downstreamLock.unlock()
            unsafe lock.lock()
            let parent = self.parent.take()
            unsafe lock.unlock()
            parent?.disassociate(self)
        }

        override func offer(_ output: Output) {
            fulfill(.success(output))
        }

        override func finish(completion: Subscribers.Completion<Failure>) {
            switch completion {
            case .finished:
                assertionFailure("unreachable")

            case .failure(let error):
                fulfill(.failure(error))
            }
        }

        override func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            guard case .active(let downstream, hasAnyDemand: _) = state else {
                unsafe lock.unlock()
                return
            }
            state = .active(downstream, hasAnyDemand: true)

            if let parent, let result = parent.result {
                state = .terminal
                unsafe lock.unlock()
                unsafe downstreamLock.lock()
                lockedFulfill(downstream: downstream, result: result)
                unsafe downstreamLock.unlock()
                parent.disassociate(self)
            } else {
                unsafe lock.unlock()
            }
        }

        override func cancel() {
            unsafe lock.lock()
            switch state {
            case .active:
                state = .terminal
                let parent = self.parent.take()
                unsafe lock.unlock()
                parent?.disassociate(self)

            case .terminal:
                unsafe lock.unlock()
            }
        }

        var description: String { return "Future" }

        var customMirror: Mirror {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            let children: [Mirror.Child] = [
                ("parent", parent as Any),
                ("downstream", state.downstream as Any),
                ("hasAnyDemand", state.hasAnyDemand),
                ("subject", parent as Any),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}

extension Future {

    public typealias Promise = (Result<Output, Failure>) -> Void

    private func promise(_ result: Result<Output, Failure>) {
        unsafe lock.lock()
        guard self.result == nil else {
            unsafe lock.unlock()
            return
        }
        self.result = result
        let downstreams = self.downstreams.take()
        unsafe lock.unlock()
        switch result {
        case .success(let output):
            downstreams.forEach { $0.offer(output) }

        case .failure(let error):
            downstreams.forEach { $0.finish(completion: .failure(error)) }
        }
    }

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Output == Downstream.Input, Failure == Downstream.Failure {
        let conduit = Conduit(parent: self, downstream: subscriber)
        unsafe lock.lock()
        if let result = self.result {
            downstreams.insert(conduit)
            unsafe lock.unlock()
            subscriber.receive(subscription: conduit)
            conduit.fulfill(result)
        } else {
            downstreams.insert(conduit)
            unsafe lock.unlock()
            subscriber.receive(subscription: conduit)
        }
    }

    private func disassociate(_ conduit: ConduitBase<Output, Failure>) {
        unsafe lock.lock()
        downstreams.remove(conduit)
        unsafe lock.unlock()
    }
}
