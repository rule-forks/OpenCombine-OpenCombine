public import Foundation
public import OpenCombine

#if canImport(Darwin) || swift(>=5.1)
    extension PropertyListDecoder: TopLevelDecoder {
        public typealias Input = Data
    }
#endif
