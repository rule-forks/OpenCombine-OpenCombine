public import Dispatch
import OpenCombine

extension DispatchQueue.OCombine {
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
}
