public import Foundation

extension RunLoop.OCombine {
    public struct SchedulerTimeType: Strideable, Codable, Hashable {
        public var date: Date

        public init(_ date: Date) {
            self.date = date
        }
    }
}
