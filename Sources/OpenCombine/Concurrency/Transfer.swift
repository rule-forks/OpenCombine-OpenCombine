// SAFETY: immutable; made to hand one input to the one task it resumes, and the subscriber keeps no use of it.
internal struct Transfer<Value>: @unchecked Sendable {
    internal let value: Value
}
