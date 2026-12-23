internal func APIViolationValueBeforeSubscription(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError(
        """
        API Violation: received an unexpected value before receiving a Subscription
        """,
        file: file,
        line: line
    )
}

internal func APIViolationUnexpectedCompletion(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("API Violation: received an unexpected completion", file: file, line: line)
}

internal func abstractMethod(file: StaticString = #file, line: UInt = #line) -> Never {
    fatalError("Abstract method call", file: file, line: line)
}

internal func APIViolationZeroDemand(
    file: StaticString = #file,
    line: UInt = #line
) -> Never {
    fatalError("API Violation: demand must not be zero", file: file, line: line)
}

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
