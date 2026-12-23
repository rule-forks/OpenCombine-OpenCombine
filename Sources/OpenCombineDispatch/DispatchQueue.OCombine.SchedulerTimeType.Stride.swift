public import Dispatch
public import OpenCombine

extension DispatchQueue.OCombine.SchedulerTimeType {
    public struct Stride: SchedulerTimeIntervalConvertible,
        Comparable,
        SignedNumeric,
        ExpressibleByFloatLiteral,
        Hashable,
        Codable
    {
        private var _nanoseconds: Int64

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
            self = DispatchQueue.OCombine.SchedulerTimeType(referenceTime)
                .distance(to: DispatchQueue.OCombine.SchedulerTimeType(referenceTime + timeInterval))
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
    }
}

extension DispatchQueue.OCombine.SchedulerTimeType.Stride {
    public typealias FloatLiteralType = Double

    public typealias IntegerLiteralType = Int

    public typealias Magnitude = Int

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

    public static func < (lhs: DispatchQueue.OCombine.SchedulerTimeType.Stride, rhs: DispatchQueue.OCombine.SchedulerTimeType.Stride) -> Bool {
        return lhs._nanoseconds < rhs._nanoseconds
    }

    public static func * (lhs: DispatchQueue.OCombine.SchedulerTimeType.Stride, rhs: DispatchQueue.OCombine.SchedulerTimeType.Stride) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: 0)
    }

    public static func + (lhs: DispatchQueue.OCombine.SchedulerTimeType.Stride, rhs: DispatchQueue.OCombine.SchedulerTimeType.Stride) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: lhs._nanoseconds + rhs._nanoseconds)
    }

    public static func - (lhs: DispatchQueue.OCombine.SchedulerTimeType.Stride, rhs: DispatchQueue.OCombine.SchedulerTimeType.Stride) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: lhs._nanoseconds - rhs._nanoseconds)
    }

    public static func -= (lhs: inout DispatchQueue.OCombine.SchedulerTimeType.Stride, rhs: DispatchQueue.OCombine.SchedulerTimeType.Stride) {
        lhs._nanoseconds -= rhs._nanoseconds
    }

    public static func *= (lhs: inout DispatchQueue.OCombine.SchedulerTimeType.Stride, rhs: DispatchQueue.OCombine.SchedulerTimeType.Stride) {
        lhs._nanoseconds = 0
    }

    public static func += (lhs: inout DispatchQueue.OCombine.SchedulerTimeType.Stride, rhs: DispatchQueue.OCombine.SchedulerTimeType.Stride) {
        lhs._nanoseconds += rhs._nanoseconds
    }

    public static func seconds(_ value: Double) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        let nanoseconds = value * 1_000_000_000
        if nanoseconds >= Double(Int64.max) {
            return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: .max)
        }
        if nanoseconds <= Double(Int64.min) {
            return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: .min)
        }
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: Int64(nanoseconds))
    }

    public static func seconds(_ value: Int) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(
            magnitude: clampedIntProduct(
                Int64(value),
                1_000_000_000
            )
        )
    }

    public static func milliseconds(_ value: Int) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: clampedIntProduct(Int64(value), 1_000_000))
    }

    public static func microseconds(_ value: Int) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: clampedIntProduct(Int64(value), 1_000))
    }

    public static func nanoseconds(_ value: Int) -> DispatchQueue.OCombine.SchedulerTimeType.Stride {
        return DispatchQueue.OCombine.SchedulerTimeType.Stride(magnitude: Int64(value))
    }
}
