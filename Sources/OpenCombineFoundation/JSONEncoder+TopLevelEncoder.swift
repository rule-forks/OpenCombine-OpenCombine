public import Foundation
public import OpenCombine

extension JSONEncoder: TopLevelEncoder {
    public typealias Output = Data
}
