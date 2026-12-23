public import Foundation
public import OpenCombine

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Foundation.Timer.OCombine.TimerPublisher {
    @safe
    final class Inner<Downstream: Subscriber>: Subscription
    where Downstream.Input == Date, Downstream.Failure == Never {
        private var downstream: Downstream?

        private var pending = Subscribers.Demand.none

        private weak var parent: Foundation.Timer.OCombine.TimerPublisher?

        private let lock = unsafe UnfairLock.allocate()

        init(parent: Foundation.Timer.OCombine.TimerPublisher, downstream: Downstream) {
            self.parent = parent
            self.downstream = downstream
        }

        deinit {
            unsafe lock.deallocate()
        }
    }
}

extension Foundation.Timer.OCombine.TimerPublisher.Inner {
    func send(_ date: Date) {
        unsafe lock.lock()
        guard let downstream = self.downstream, pending != .none else {
            unsafe lock.unlock()
            return
        }
        pending -= 1
        unsafe lock.unlock()
        let newDemand = downstream.receive(date)
        if newDemand == .none {
            return
        }
        unsafe lock.lock()
        pending += newDemand
        unsafe lock.unlock()
    }

    func request(_ demand: Subscribers.Demand) {
        unsafe lock.lock()
        if downstream == nil {
            unsafe lock.unlock()
            return
        }
        pending += demand
        unsafe lock.unlock()
    }

    func cancel() {
        unsafe lock.lock()
        if downstream.take() == nil {
            unsafe lock.unlock()
            return
        }
        unsafe lock.unlock()
        parent?.disconnect(combineIdentifier)
    }
}
