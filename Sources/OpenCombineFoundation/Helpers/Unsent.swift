private struct Unsent {
    var action: () -> Void
}

private struct Sent {
    var action: @Sendable () -> Void
}

@unsafe
internal func sendable(_ action: @escaping () -> Void) -> @Sendable () -> Void {
    unsafe unsafeBitCast(Unsent(action: action), to: Sent.self).action
}
