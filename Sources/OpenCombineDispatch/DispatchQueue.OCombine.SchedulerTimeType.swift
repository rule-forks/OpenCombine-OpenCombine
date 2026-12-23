public import Dispatch
import OpenCombine

extension DispatchQueue.OCombine {
    public struct SchedulerTimeType: Strideable, Codable, Hashable {
        public var dispatchTime: DispatchTime

        public init(_ time: DispatchTime) {
            dispatchTime = time
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            dispatchTime = try .init(uptimeNanoseconds: container.decode(UInt64.self))
        }
    }
}

extension DispatchQueue.OCombine.SchedulerTimeType {
    public func distance(to other: DispatchQueue.OCombine.SchedulerTimeType) -> Stride {
        return Stride(dispatchTime.polyfillDistance(to: other.dispatchTime))
    }

    public func advanced(by stride: Stride) -> DispatchQueue.OCombine.SchedulerTimeType {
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
}
