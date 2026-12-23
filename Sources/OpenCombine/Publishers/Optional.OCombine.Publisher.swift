extension Optional.OCombine {
    public struct Publisher: OpenCombine.Publisher {
        public let output: Wrapped?

        public init(_ output: Output?) {
            self.output = output
        }
    }
}

extension Optional.OCombine.Publisher: Equatable where Wrapped: Equatable {}
