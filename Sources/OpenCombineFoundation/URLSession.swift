public import Foundation
public import OpenCombine

#if canImport(FoundationNetworking)
    public import FoundationNetworking
#endif

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension URLSession {

    public struct OCombine {

        public let session: URLSession

        public init(_ session: URLSession) {
            self.session = session
        }

        public struct DataTaskPublisher: Publisher {

            public typealias Output = (data: Data, response: URLResponse)

            public typealias Failure = URLError

            public let request: URLRequest

            public let session: URLSession

            public init(request: URLRequest, session: URLSession) {
                self.request = request
                self.session = session
            }

            public func receive<Downstream: Subscriber>(subscriber: Downstream)
            where Downstream.Failure == Failure, Downstream.Input == Output {
                let subscription = Inner(parent: self, downstream: subscriber)
                subscriber.receive(subscription: subscription)
            }
        }

        public func dataTaskPublisher(for url: URL) -> DataTaskPublisher {
            return dataTaskPublisher(for: URLRequest(url: url))
        }

        public func dataTaskPublisher(for request: URLRequest) -> DataTaskPublisher {
            return .init(request: request, session: session)
        }
    }

    #if !canImport(Combine)
        public typealias DataTaskPublisher = OCombine.DataTaskPublisher
    #endif
}

extension URLSession {

    public var ocombine: OCombine { return .init(self) }

    #if !canImport(Combine)
        public func dataTaskPublisher(for url: URL) -> DataTaskPublisher {
            return ocombine.dataTaskPublisher(for: url)
        }

        public func dataTaskPublisher(for request: URLRequest) -> DataTaskPublisher {
            return ocombine.dataTaskPublisher(for: request)
        }
    #endif
}

extension URLSession.OCombine.DataTaskPublisher {
    @safe
    private class Inner<Downstream: Subscriber>: Subscription,
        CustomStringConvertible,
        CustomReflectable,
        CustomPlaygroundDisplayConvertible,
        // SAFETY: `lock` guards `parent`, `downstream`, `demand` and `task` after init.
        @unchecked Sendable
    where
        Downstream.Input == (data: Data, response: URLResponse),
        Downstream.Failure == URLError
    {
        private let lock = unsafe UnfairLock.allocate()

        private var parent: URLSession.OCombine.DataTaskPublisher?

        private var downstream: Downstream?

        private var demand = Subscribers.Demand.none

        private var task: URLSessionDataTask?

        fileprivate init(
            parent: URLSession.OCombine.DataTaskPublisher,
            downstream: Downstream
        ) {
            self.parent = parent
            self.downstream = downstream
        }

        deinit {
            unsafe lock.deallocate()
        }

        func request(_ demand: Subscribers.Demand) {
            demand.assertNonZero()
            unsafe lock.lock()
            guard let parent = self.parent else {
                unsafe lock.unlock()
                return
            }
            if self.task == nil {
                task = parent.session.dataTask(
                    with: parent.request,
                    completionHandler: { self.handleResponse(data: $0, response: $1, error: $2) }
                )
            }
            self.demand += demand
            let task = self.task
            unsafe lock.unlock()
            task?.resume()
        }

        private func handleResponse(data: Data?, response: URLResponse?, error: any Swift.Error?) {
            unsafe lock.lock()
            guard demand > 0, parent != nil, let downstream = self.downstream else {
                unsafe lock.unlock()
                return
            }
            lockedTerminate()
            unsafe lock.unlock()
            switch (data, response, error) {
            case (let data, let response?, nil):
                _ = downstream.receive((data ?? Data(), response))
                downstream.receive(completion: .finished)

            case (_, _, let error as URLError):
                downstream.receive(completion: .failure(error))

            default:
                downstream.receive(completion: .failure(URLError(.unknown)))
            }
        }

        func cancel() {
            unsafe lock.lock()
            guard parent != nil else {
                unsafe lock.unlock()
                return
            }
            let task = self.task
            lockedTerminate()
            unsafe lock.unlock()
            task?.cancel()
        }

        private func lockedTerminate() {
            parent = nil
            downstream = nil
            demand = .none
            task = nil
        }

        var description: String { return "DataTaskPublisher" }

        var customMirror: Mirror {
            unsafe lock.lock()
            defer { unsafe lock.unlock() }
            let children: [Mirror.Child] = [
                ("task", task as Any),
                ("downstream", downstream as Any),
                ("parent", parent as Any),
                ("demand", demand),
            ]
            return Mirror(self, children: children)
        }

        var playgroundDescription: Any { return description }
    }
}
