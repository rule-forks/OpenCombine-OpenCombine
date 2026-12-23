public import Foundation
public import OpenCombine

extension JSONDecoder: TopLevelDecoder {
    public typealias Input = Data
}
