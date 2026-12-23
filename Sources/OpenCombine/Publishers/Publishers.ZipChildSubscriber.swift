final class ZipChildSubscriber<Upstream: Publisher, Downstream: Subscriber>
where Upstream.Failure == Downstream.Failure {

    final var state: ZipChildState = .waitingForSubscription
    final var upstreamSubscription: any Subscription?
    private var values = [Upstream.Output]()
    private unowned let parent: ZipInnerBase<Downstream>
    let childIndex: Int

    init(_ parent: ZipInnerBase<Downstream>, _ childIndex: Int) {
        self.parent = parent
        self.childIndex = childIndex
    }
}

extension ZipChildSubscriber: ZipChildSubscription {
    final var hasValue: Bool {
        return !values.isEmpty
    }
}

extension ZipChildSubscriber: Subscription {
    final func request(_ demand: Subscribers.Demand) {
        upstreamSubscription?.request(demand)
    }
}

extension ZipChildSubscriber: Cancellable {
    final func cancel() {
        upstreamSubscription?.cancel()
        upstreamSubscription = nil
    }
}

extension ZipChildSubscriber: Subscriber {
    final func receive(subscription: any Subscription) {
        if upstreamSubscription == nil {
            upstreamSubscription = subscription
            parent.receivedSubscription(for: self)
        } else {
            subscription.cancel()
        }
    }

    final func receive(_ input: Input) -> Subscribers.Demand {
        return parent.receivedChildValue(child: self) { values.append(input) }
    }

    final func receive(completion: Subscribers.Completion<Failure>) {
        parent.receivedCompletion(completion, forChild: self)
    }
}

extension ZipChildSubscriber {
    typealias Input = Upstream.Output
    typealias Failure = Upstream.Failure

    final func dequeueValue() -> Upstream.Output {
        return values.remove(at: 0)
    }
}
