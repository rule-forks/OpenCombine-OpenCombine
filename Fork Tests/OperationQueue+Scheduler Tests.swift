// `cancel()` races the queue that runs a repeating operation.
#if !canImport(Darwin)
    import Foundation
    import OpenCombine
    import OpenCombineFoundation
    import Testing

    @Suite
    struct `OperationQueue+Scheduler Tests` {
        @Test
        func `cancelling repeating actions while they run ends them`() {
            let queue = OperationQueue()
            let scheduler = queue.ocombine
            let repeating = (0..<200).map { _ in
                scheduler.schedule(after: scheduler.now, interval: .microseconds(100)) {}
            }
            Thread.sleep(forTimeInterval: 0.05)

            for cancellable in repeating { cancellable.cancel() }
            queue.waitUntilAllOperationsAreFinished()

            #expect(queue.operationCount == 0)
        }
    }
#endif
