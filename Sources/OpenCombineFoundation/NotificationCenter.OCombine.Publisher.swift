public import Foundation
public import OpenCombine

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension NotificationCenter.OCombine {
    public struct Publisher: OpenCombine.Publisher {
        public let center: NotificationCenter

        public let name: Notification.Name

        public let object: AnyObject?

        public init(
            center: NotificationCenter,
            name: Notification.Name,
            object: AnyObject? = nil
        ) {
            self.center = center
            self.name = name
            self.object = object
        }
    }
}
