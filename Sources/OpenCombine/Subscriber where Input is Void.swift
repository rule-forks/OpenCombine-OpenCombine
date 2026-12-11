extension Subscriber where Input == Void {

    public func receive() -> Subscribers.Demand {
        return receive(())
    }
}
