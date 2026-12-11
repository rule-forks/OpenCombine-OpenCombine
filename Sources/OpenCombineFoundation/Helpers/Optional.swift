extension Optional {
    internal mutating func take() -> Optional {
        let taken = self
        self = nil
        return taken
    }
}
