import OpenCombine

extension Subscribers.Demand {
    internal func assertNonZero(
        file: StaticString = #file,
        line: UInt = #line
    ) {
        if self == .none {
            APIViolationZeroDemand(file: file, line: line)
        }
    }
}

private func APIViolationZeroDemand(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("API Violation: demand must not be zero", file: file, line: line)
}
