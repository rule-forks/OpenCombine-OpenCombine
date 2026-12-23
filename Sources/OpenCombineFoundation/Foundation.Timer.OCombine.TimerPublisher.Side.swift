public import Foundation
import OpenCombine

extension Foundation.Timer.OCombine.TimerPublisher {
    struct Side {
        let send: (Date) -> Void

        init<Downstream: Subscriber>(_ inner: Inner<Downstream>)
        where Downstream.Input == Date, Downstream.Failure == Never {
            send = inner.send
        }
    }
}
