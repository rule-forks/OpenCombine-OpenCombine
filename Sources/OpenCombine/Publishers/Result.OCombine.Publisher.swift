extension Result.OCombine {
    public struct Publisher: OpenCombine.Publisher {
        public let result: Result

        public init(_ result: Result) {
            self.result = result
        }

        public init(_ output: Output) {
            self.init(.success(output))
        }

        public init(_ failure: Failure) {
            self.init(.failure(failure))
        }
    }
}

extension Result.OCombine.Publisher: Equatable
where Output: Equatable, Failure: Equatable {
}
