#if canImport(_Concurrency) && compiler(>=5.5)
    import _Concurrency
#endif

extension Subscribers {

    public struct Demand: Equatable,
        Comparable,
        Hashable,
        Codable,
        CustomStringConvertible
    {
        @usableFromInline
        internal let rawValue: UInt

        @inline(__always)
        @inlinable
        internal init(rawValue: UInt) {
            self.rawValue = min(UInt(Int.max) + 1, rawValue)
        }

        public init(from decoder: any Decoder) throws {
            try self.init(rawValue: decoder.singleValueContainer().decode(UInt.self))
        }
    }
}

extension Subscribers.Demand {
    @inline(__always)
    @inlinable
    public static var unlimited: Subscribers.Demand {
        return Subscribers.Demand(rawValue: .max)
    }

    @inline(__always)
    @inlinable
    public static var none: Subscribers.Demand { return .max(0) }

    @inline(__always)
    @inlinable
    public static func max(_ value: Int) -> Subscribers.Demand {
        precondition(value >= 0, "demand cannot be negative")
        return Subscribers.Demand(rawValue: UInt(value))
    }

    public var description: String {
        guard self == .unlimited else {
            return "max(\(rawValue))"
        }
        return "unlimited"
    }

    @inline(__always)
    @inlinable
    public static func + (lhs: Subscribers.Demand, rhs: Subscribers.Demand) -> Subscribers.Demand {
        switch (lhs, rhs) {
        case (.unlimited, _):
            return .unlimited

        case (_, .unlimited):
            return .unlimited

        default:
            let (sum, isOverflow) = Int(lhs.rawValue)
                .addingReportingOverflow(Int(rhs.rawValue))
            return isOverflow ? .unlimited : .max(sum)
        }
    }

    @inline(__always)
    @inlinable
    public static func += (lhs: inout Subscribers.Demand, rhs: Subscribers.Demand) {
        if lhs == .unlimited { return }
        lhs = lhs + rhs
    }

    @inline(__always)
    @inlinable
    public static func + (lhs: Subscribers.Demand, rhs: Int) -> Subscribers.Demand {
        if lhs == .unlimited {
            return .unlimited
        }
        let (sum, isOverflow) = Int(lhs.rawValue).addingReportingOverflow(rhs)
        return isOverflow ? .unlimited : .max(sum)
    }

    @inline(__always)
    @inlinable
    public static func += (lhs: inout Subscribers.Demand, rhs: Int) {
        lhs = lhs + rhs
    }

    public static func * (lhs: Subscribers.Demand, rhs: Int) -> Subscribers.Demand {
        if lhs == .unlimited {
            return .unlimited
        }
        let (product, isOverflow) = Int(lhs.rawValue)
            .multipliedReportingOverflow(by: rhs)
        return isOverflow ? .unlimited : .max(product)
    }

    @inline(__always)
    @inlinable
    public static func *= (lhs: inout Subscribers.Demand, rhs: Int) {
        lhs = lhs * rhs
    }

    @inline(__always)
    @inlinable
    public static func - (lhs: Subscribers.Demand, rhs: Subscribers.Demand) -> Subscribers.Demand {
        switch (lhs, rhs) {
        case (.unlimited, _):
            return .unlimited

        case (_, .unlimited):
            return .none

        default:
            let (difference, isOverflow) = Int(lhs.rawValue)
                .subtractingReportingOverflow(Int(rhs.rawValue))
            return isOverflow ? .none : .max(difference)
        }
    }

    @inline(__always)
    @inlinable
    public static func -= (lhs: inout Subscribers.Demand, rhs: Subscribers.Demand) {
        lhs = lhs - rhs
    }

    @inline(__always)
    @inlinable
    public static func - (lhs: Subscribers.Demand, rhs: Int) -> Subscribers.Demand {
        if lhs == .unlimited {
            return .unlimited
        }

        let (difference, isOverflow) = Int(lhs.rawValue)
            .subtractingReportingOverflow(rhs)
        return isOverflow ? .none : .max(difference)
    }

    @inline(__always)
    @inlinable
    public static func -= (lhs: inout Subscribers.Demand, rhs: Int) {
        if lhs == .unlimited { return }
        lhs = lhs - rhs
    }

    @inline(__always)
    @inlinable
    public static func > (lhs: Subscribers.Demand, rhs: Int) -> Bool {
        guard lhs == .unlimited else {
            return Int(lhs.rawValue) > rhs
        }
        return true
    }

    @inline(__always)
    @inlinable
    public static func >= (lhs: Subscribers.Demand, rhs: Int) -> Bool {
        guard lhs == .unlimited else {
            return Int(lhs.rawValue) >= rhs
        }
        return true
    }

    @inline(__always)
    @inlinable
    public static func > (lhs: Int, rhs: Subscribers.Demand) -> Bool {
        guard rhs == .unlimited else {
            return lhs > Int(rhs.rawValue)
        }
        return false
    }

    @inline(__always)
    @inlinable
    public static func >= (lhs: Int, rhs: Subscribers.Demand) -> Bool {
        guard rhs == .unlimited else {
            return lhs >= Int(rhs.rawValue)
        }
        return false
    }

    @inline(__always)
    @inlinable
    public static func < (lhs: Subscribers.Demand, rhs: Int) -> Bool {
        guard lhs == .unlimited else {
            return Int(lhs.rawValue) < rhs
        }
        return false
    }

    @inline(__always)
    @inlinable
    public static func < (lhs: Int, rhs: Subscribers.Demand) -> Bool {
        guard rhs == .unlimited else {
            return lhs < Int(rhs.rawValue)
        }
        return true
    }

    @inline(__always)
    @inlinable
    public static func <= (lhs: Subscribers.Demand, rhs: Int) -> Bool {
        guard lhs == .unlimited else {
            return Int(lhs.rawValue) <= rhs
        }
        return false
    }

    @inline(__always)
    @inlinable
    public static func <= (lhs: Int, rhs: Subscribers.Demand) -> Bool {
        guard rhs == .unlimited else {
            return lhs <= Int(rhs.rawValue)
        }
        return true
    }

    @inline(__always)
    @inlinable
    public static func < (lhs: Subscribers.Demand, rhs: Subscribers.Demand) -> Bool {
        switch (lhs, rhs) {
        case (.unlimited, _):
            return false

        case (_, .unlimited):
            return true

        default:
            return lhs.rawValue < rhs.rawValue
        }
    }

    @inline(__always)
    @inlinable
    public static func <= (lhs: Subscribers.Demand, rhs: Subscribers.Demand) -> Bool {
        switch (lhs, rhs) {
        case (.unlimited, .unlimited):
            return true

        case (.unlimited, _):
            return false

        case (_, .unlimited):
            return true

        default:
            return lhs.rawValue <= rhs.rawValue
        }
    }

    @inline(__always)
    @inlinable
    public static func >= (lhs: Subscribers.Demand, rhs: Subscribers.Demand) -> Bool {
        switch (lhs, rhs) {
        case (.unlimited, .unlimited):
            return true

        case (.unlimited, _):
            return true

        case (_, .unlimited):
            return false

        default:
            return lhs.rawValue >= rhs.rawValue
        }
    }

    @inline(__always)
    @inlinable
    public static func > (lhs: Subscribers.Demand, rhs: Subscribers.Demand) -> Bool {
        switch (lhs, rhs) {
        case (.unlimited, .unlimited):
            return false

        case (.unlimited, _):
            return true

        case (_, .unlimited):
            return false

        default:
            return lhs.rawValue > rhs.rawValue
        }
    }

    @inline(__always)
    @inlinable
    public static func == (lhs: Subscribers.Demand, rhs: Int) -> Bool {
        guard lhs == .unlimited else {
            return Int(lhs.rawValue) == rhs
        }
        return false
    }

    @inlinable
    public static func != (lhs: Subscribers.Demand, rhs: Int) -> Bool {
        guard lhs == .unlimited else {
            return Int(lhs.rawValue) != rhs
        }
        return true
    }

    @inlinable
    public static func == (lhs: Int, rhs: Subscribers.Demand) -> Bool {
        guard rhs == .unlimited else {
            return rhs.rawValue == lhs
        }
        return false
    }

    @inlinable
    public static func != (lhs: Int, rhs: Subscribers.Demand) -> Bool {
        guard rhs == .unlimited else {
            return Int(rhs.rawValue) != lhs
        }
        return true
    }

    @inlinable
    public static func == (lhs: Subscribers.Demand, rhs: Subscribers.Demand) -> Bool {
        return lhs.rawValue == rhs.rawValue
    }

    @inlinable public var max: Int? {
        guard self == .unlimited else {
            return Int(rawValue)
        }
        return nil
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

#if canImport(_Concurrency) && compiler(>=5.5) || compiler(>=5.5.1)
    extension Subscribers.Demand: Sendable {}
#endif

extension Subscribers.Demand {
    internal func assertNonZero(
        file: StaticString = #file,
        line: UInt = #line
    ) {
        if self == .none {
            APIViolationZeroDemand(file: file, line: line)
        }
    }
}
