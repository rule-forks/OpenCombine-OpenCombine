public import Dispatch
public import OpenCombine

extension DispatchQueue {

    public struct OCombine: Scheduler {

        public let queue: DispatchQueue

        public init(_ queue: DispatchQueue) {
            self.queue = queue
        }

        public struct SchedulerTimeType: Strideable, Codable, Hashable {

            public var dispatchTime: DispatchTime

            public init(_ time: DispatchTime) {
                dispatchTime = time
            }

            public func distance(to other: SchedulerTimeType) -> Stride {
                return Stride(dispatchTime.polyfillDistance(to: other.dispatchTime))
            }

            public func advanced(by stride: Stride) -> SchedulerTimeType {
                return stride.magnitude == .max
                    ? .init(.distantFuture)
                    : .init(dispatchTime + stride.timeInterval)
            }

            public func hash(into hasher: inout Hasher) {
                // swift-linter:disable:next raw value access
                // REASON: Dispatch's DispatchTime gives its value as rawValue; == compares it.
                hasher.combine(dispatchTime.rawValue)
            }

            public func encode(to encoder: any Encoder) throws {
                var container = encoder.singleValueContainer()
                try container.encode(dispatchTime.uptimeNanoseconds)
            }

            public init(from decoder: any Decoder) throws {
                let container = try decoder.singleValueContainer()
                dispatchTime = try .init(uptimeNanoseconds: container.decode(UInt64.self))
            }

            public struct Stride: SchedulerTimeIntervalConvertible,
                Comparable,
                SignedNumeric,
                ExpressibleByFloatLiteral,
                Hashable,
                Codable
            {

                public typealias FloatLiteralType = Double

                public typealias IntegerLiteralType = Int

                public typealias Magnitude = Int

                private var _nanoseconds: Int64

                public var magnitude: Int {
                    get {
                        return Int(_nanoseconds)
                    }
                    set {
                        _nanoseconds = Int64(newValue)
                    }
                }

                public var timeInterval: DispatchTimeInterval {
                    return .nanoseconds(magnitude)
                }

                private init(magnitude: Int64) {
                    _nanoseconds = magnitude
                }

                public init(_ timeInterval: DispatchTimeInterval) {
                    switch timeInterval {
                    case .seconds(let seconds):
                        self = .seconds(seconds)

                    case .milliseconds(let milliseconds):
                        self = .milliseconds(milliseconds)

                    case .microseconds(let microseconds):
                        self = .microseconds(microseconds)

                    case .nanoseconds(let nanoseconds):
                        self = .nanoseconds(nanoseconds)

                    #if canImport(Darwin)
                        case .never:
                            self = .nanoseconds(.max)

                        @unknown default:
                            self.init(__guessFromUnknown: timeInterval)
                    #else
                        default:
                            if case .never = timeInterval {
                                self = .nanoseconds(.max)
                            } else {
                                self.init(__guessFromUnknown: timeInterval)
                            }
                    #endif
                    }
                }

                public
                    init(__guessFromUnknown timeInterval: DispatchTimeInterval)
                {

                    let referenceTime = DispatchTime(uptimeNanoseconds: .max / 13)
                    self = SchedulerTimeType(referenceTime)
                        .distance(to: SchedulerTimeType(referenceTime + timeInterval))
                }

                public init(floatLiteral value: Double) {
                    self = .seconds(value)
                }

                public init(integerLiteral value: Int) {
                    self = .seconds(value)
                }

                public init?<Source: BinaryInteger>(exactly source: Source) {
                    guard let value = Int(exactly: source) else { return nil }
                    self = .seconds(value)
                }

                public static func < (lhs: Stride, rhs: Stride) -> Bool {
                    return lhs._nanoseconds < rhs._nanoseconds
                }

                public static func * (lhs: Stride, rhs: Stride) -> Stride {
                    return Stride(magnitude: 0)
                }

                public static func + (lhs: Stride, rhs: Stride) -> Stride {
                    return Stride(magnitude: lhs._nanoseconds + rhs._nanoseconds)
                }

                public static func - (lhs: Stride, rhs: Stride) -> Stride {
                    return Stride(magnitude: lhs._nanoseconds - rhs._nanoseconds)
                }

                public static func -= (lhs: inout Stride, rhs: Stride) {
                    lhs._nanoseconds -= rhs._nanoseconds
                }

                public static func *= (lhs: inout Stride, rhs: Stride) {
                    lhs._nanoseconds = 0
                }

                public static func += (lhs: inout Stride, rhs: Stride) {
                    lhs._nanoseconds += rhs._nanoseconds
                }

                public static func seconds(_ value: Double) -> Stride {
                    let nanoseconds = value * 1_000_000_000
                    if nanoseconds >= Double(Int64.max) {
                        return Stride(magnitude: .max)
                    }
                    if nanoseconds <= Double(Int64.min) {
                        return Stride(magnitude: .min)
                    }
                    return Stride(magnitude: Int64(nanoseconds))
                }

                public static func seconds(_ value: Int) -> Stride {
                    return Stride(
                        magnitude: clampedIntProduct(
                            Int64(value),
                            1_000_000_000
                        )
                    )
                }

                public static func milliseconds(_ value: Int) -> Stride {
                    return Stride(magnitude: clampedIntProduct(Int64(value), 1_000_000))
                }

                public static func microseconds(_ value: Int) -> Stride {
                    return Stride(magnitude: clampedIntProduct(Int64(value), 1_000))
                }

                public static func nanoseconds(_ value: Int) -> Stride {
                    return Stride(magnitude: Int64(value))
                }
            }
        }

        public struct SchedulerOptions {

            public var qos: DispatchQoS

            public var flags: DispatchWorkItemFlags

            public var group: DispatchGroup?

            public init(
                qos: DispatchQoS = .unspecified,
                flags: DispatchWorkItemFlags = [],
                group: DispatchGroup? = nil
            ) {
                self.qos = qos
                self.flags = flags
                self.group = group
            }
        }

        public var minimumTolerance: SchedulerTimeType.Stride {
            return .nanoseconds(0)
        }

        public var now: SchedulerTimeType {
            return .init(.now())
        }

        public func schedule(
            options: SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            let options = options ?? .init()
            nonisolated(unsafe) let action = action
            queue.async(
                group: options.group,
                qos: options.qos,
                flags: options.flags,
                execute: { unsafe action() }
            )
        }

        public func schedule(
            after date: SchedulerTimeType,
            tolerance: SchedulerTimeType.Stride,
            options: SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            let options = options ?? .init()
            nonisolated(unsafe) let action = action
            queue.asyncAfter(
                deadline: date.dispatchTime,
                qos: options.qos,
                flags: options.flags,
                execute: { unsafe action() }
            )
        }

        public func schedule(
            after date: SchedulerTimeType,
            interval: SchedulerTimeType.Stride,
            tolerance: SchedulerTimeType.Stride,
            options: SchedulerOptions?,
            _ action: @escaping () -> Void
        ) -> any Cancellable {
            let options = options ?? .init()
            nonisolated(unsafe) let action = action
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.setEventHandler(
                qos: options.qos,
                flags: options.flags,
                handler: { unsafe action() }
            )
            timer.schedule(
                deadline: date.dispatchTime,
                repeating: interval.timeInterval,
                leeway: tolerance.timeInterval
            )
            timer.resume()
            return AnyCancellable(timer.cancel)
        }
    }

    public var ocombine: OCombine {
        return OCombine(self)
    }
}

#if !canImport(Combine)
    extension DispatchQueue: OpenCombine.Scheduler {

        public typealias SchedulerOptions = OCombine.SchedulerOptions

        public typealias SchedulerTimeType = OCombine.SchedulerTimeType

        public var minimumTolerance: OCombine.SchedulerTimeType.Stride {
            return ocombine.minimumTolerance
        }

        public var now: OCombine.SchedulerTimeType {
            return ocombine.now
        }

        public func schedule(
            options: OCombine.SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            ocombine.schedule(options: options, action)
        }

        public func schedule(
            after date: OCombine.SchedulerTimeType,
            tolerance: OCombine.SchedulerTimeType.Stride,
            options: OCombine.SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            ocombine.schedule(after: date, tolerance: tolerance, options: options, action)
        }

        public func schedule(
            after date: OCombine.SchedulerTimeType,
            interval: OCombine.SchedulerTimeType.Stride,
            tolerance: OCombine.SchedulerTimeType.Stride,
            options: OCombine.SchedulerOptions?,
            _ action: @escaping () -> Void
        ) -> any Cancellable {
            return ocombine.schedule(
                after: date,
                interval: interval,
                tolerance: tolerance,
                options: options,
                action
            )
        }
    }
#endif

private func clampedIntProduct(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    assert(rhs > 0, "multiplier must be positive")
    let (result, overflow) = lhs.multipliedReportingOverflow(by: rhs)
    if overflow {
        return lhs > 0 ? .max : .min
    }
    return result
}

extension DispatchTime {

    fileprivate func polyfillDistance(to other: DispatchTime) -> DispatchTimeInterval {
        #if canImport(Darwin) && compiler(>=5.1)
            if #available(macOS 12.0, iOS 15.0, watchOS 8.0, tvOS 15.0, *) {
                return distance(to: other)
            }
        #endif
        let start = rawValue
        let end = other.rawValue
        guard end >= start else {
            let result = start &- end
            guard result > UInt64(Int.max) else {
                return .nanoseconds(-Int(result))
            }
            return .never
        }
        let result = end &- start
        guard result > UInt64(Int.max) else {
            return .nanoseconds(Int(result))
        }
        return .never
    }
}
