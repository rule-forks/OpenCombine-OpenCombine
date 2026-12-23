public import Foundation
public import OpenCombine

extension Foundation.Timer.OCombine.TimerPublisher {
    struct CancellableTimer: Cancellable {
        let timer: Foundation.Timer
        let publisher: Foundation.Timer.OCombine.TimerPublisher
    }
}

extension Foundation.Timer.OCombine.TimerPublisher.CancellableTimer {
    func cancel() {
        publisher.disconnectAll()
        timer.invalidate()
    }
}
