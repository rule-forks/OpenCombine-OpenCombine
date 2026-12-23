#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Record {
    public struct Recording {
        private var state: State

        public private(set) var output: [Output]

        public private(set) var completion: Subscribers.Completion<Failure>

        public init() {
            state = .input
            output = []
            completion = .finished
        }

        public init(
            output: [Output],
            completion: Subscribers.Completion<Failure> = .finished
        ) {
            self.state = .complete
            self.output = output
            self.completion = completion
        }
    }
}

extension Record.Recording {
    public typealias Input = Output

    public mutating func receive(_ input: Input) {
        precondition(
            state == .input,
            "Receiving values after completion is not allowed"
        )
        output.append(input)
    }

    public mutating func receive(completion: Subscribers.Completion<Failure>) {
        precondition(
            state == .input,
            "Receiving completion more than once is not allowed"
        )
        self.completion = completion
        self.state = .complete
    }
}

extension Record.Recording {
    private enum State {
        case input
        case complete
    }
}
