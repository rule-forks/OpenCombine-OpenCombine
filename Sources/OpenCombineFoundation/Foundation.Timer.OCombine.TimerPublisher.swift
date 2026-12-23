public import Foundation
public import OpenCombine

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Foundation.Timer {

    public static func publish(
        every interval: TimeInterval,
        tolerance _: TimeInterval? = nil,
        on runLoop: RunLoop,
        in mode: RunLoop.Mode,
        options: RunLoop.OCombine.SchedulerOptions? = nil
    ) -> OCombine.TimerPublisher {
        return .init(interval: interval, runLoop: runLoop, mode: mode, options: options)
    }

    public enum OCombine {

        @safe
        public final class TimerPublisher: ConnectablePublisher {
            public typealias Output = Date
            public typealias Failure = Never

            public let interval: TimeInterval
            public let tolerance: TimeInterval?
            public let runLoop: RunLoop
            public let mode: RunLoop.Mode
            public let options: RunLoop.OCombine.SchedulerOptions?

            private var sides = [CombineIdentifier: Side]()

            private let lock = unsafe UnfairLock.allocate()

            public init(
                interval: TimeInterval,
                tolerance: TimeInterval? = nil,
                runLoop: RunLoop,
                mode: RunLoop.Mode,
                options: RunLoop.OCombine.SchedulerOptions? = nil
            ) {
                self.interval = interval
                self.tolerance = tolerance
                self.runLoop = runLoop
                self.mode = mode
                self.options = options
            }

            deinit {
                unsafe lock.deallocate()
            }

            public func receive<Downstream: Subscriber>(subscriber: Downstream)
            where Failure == Downstream.Failure, Output == Downstream.Input {
                let inner = Inner(parent: self, downstream: subscriber)
                unsafe lock.lock()
                sides[inner.combineIdentifier] = Side(inner)
                unsafe lock.unlock()
                subscriber.receive(subscription: inner)
            }

            public func connect() -> any Cancellable {
                let timer = Timer(timeInterval: interval, repeats: true, block: fire)
                timer.tolerance = tolerance ?? 0
                runLoop.add(timer, forMode: mode)
                return CancellableTimer(timer: timer, publisher: self)
            }

            private func fire(_ timer: Timer) {
                unsafe lock.lock()
                let sides = self.sides
                unsafe lock.unlock()
                let now = Date()
                for side in sides.values {
                    side.send(now)
                }
            }

            private func disconnectAll() {
                unsafe lock.lock()
                sides = [:]
                unsafe lock.unlock()
            }

            private func disconnect(_ innerID: CombineIdentifier) {
                unsafe lock.lock()
                sides[innerID] = nil
                unsafe lock.unlock()
            }

            private struct Side {
                let send: (Date) -> Void

                init<Downstream: Subscriber>(_ inner: Inner<Downstream>)
                where Downstream.Input == Date, Downstream.Failure == Never {
                    send = inner.send
                }
            }

            private struct CancellableTimer: Cancellable {
                let timer: Timer
                let publisher: TimerPublisher

                func cancel() {
                    publisher.disconnectAll()
                    timer.invalidate()
                }
            }

            @safe
            private final class Inner<Downstream: Subscriber>: Subscription
            where Downstream.Input == Date, Downstream.Failure == Never {
                private var downstream: Downstream?

                private var pending = Subscribers.Demand.none

                private weak var parent: TimerPublisher?

                private let lock = unsafe UnfairLock.allocate()

                init(parent: TimerPublisher, downstream: Downstream) {
                    self.parent = parent
                    self.downstream = downstream
                }

                deinit {
                    unsafe lock.deallocate()
                }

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
        }
    }
}

#if !canImport(Combine)
    extension Foundation.Timer {

        public typealias TimerPublisher = OCombine.TimerPublisher
    }
#endif
