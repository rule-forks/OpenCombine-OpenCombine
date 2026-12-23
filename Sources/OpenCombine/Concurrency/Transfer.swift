internal struct Transfer<Value> {
    // SAFETY: immutable; made to hand one input to the one task it resumes, and the subscriber keeps no use of it.
    nonisolated(unsafe) internal let value: Value
}
