public import Foundation
public import OpenCombine

extension Timer.OCombine.TimerPublisher {
    struct CancellableTimer: Cancellable {
        let timer: Timer
        let publisher: Timer.OCombine.TimerPublisher
    }
}

extension Timer.OCombine.TimerPublisher.CancellableTimer {
    func cancel() {
        publisher.disconnectAll()
        timer.invalidate()
    }
}
