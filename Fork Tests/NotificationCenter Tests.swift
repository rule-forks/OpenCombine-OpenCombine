// Stands in for OpenCombine's NotificationCenterTests, which builds on Darwin only.
#if !canImport(Darwin)
    import Foundation
    import OpenCombine
    import OpenCombineFoundation
    import Testing

    @Suite
    struct `NotificationCenter Tests` {
        let name = Notification.Name("OpenCombine Fork Tests")

        private func recorder(
            demand initial: Subscribers.Demand,
            then next: Subscribers.Demand = .none
        ) -> (subscriber: AnySubscriber<Notification, Never>, record: Record) {
            let record = Record()
            let subscriber = AnySubscriber<Notification, Never>(
                receiveSubscription: { subscription in
                    record.subscription = subscription
                    subscription.request(initial)
                },
                receiveValue: { value in
                    record.values.append(value)
                    return next
                }
            )
            return (subscriber, record)
        }

        @Test
        func `delivers as many notifications as were asked for`() throws {
            let center = NotificationCenter()
            let (subscriber, record) = recorder(demand: .max(2))
            center.ocombine.publisher(for: name).subscribe(subscriber)

            for _ in 0..<5 { center.post(name: name, object: nil) }
            #expect(record.values.count == 2)

            try #require(record.subscription).request(.max(1))
            for _ in 0..<5 { center.post(name: name, object: nil) }
            #expect(record.values.count == 3)
        }

        @Test
        func `adds the demand that a received value returns`() {
            let center = NotificationCenter()
            let (subscriber, record) = recorder(demand: .max(1), then: .max(1))
            center.ocombine.publisher(for: name).subscribe(subscriber)

            for _ in 0..<5 { center.post(name: name, object: nil) }
            #expect(record.values.count == 5)
        }

        @Test
        func `delivers nothing without demand`() {
            let center = NotificationCenter()
            let (subscriber, record) = recorder(demand: .none)
            center.ocombine.publisher(for: name).subscribe(subscriber)

            center.post(name: name, object: nil)
            #expect(record.values.isEmpty)
        }

        @Test
        func `delivers only the name and the object it was made for`() {
            let center = NotificationCenter()
            let object = Object()
            let (subscriber, record) = recorder(demand: .unlimited)
            center.ocombine.publisher(for: name, object: object).subscribe(subscriber)

            center.post(name: name, object: Object())
            center.post(name: Notification.Name("another"), object: object)
            #expect(record.values.isEmpty)

            center.post(name: name, object: object)
            #expect(record.values.count == 1)
        }

        @Test
        func `cancel ends delivery, also when called twice`() throws {
            let center = NotificationCenter()
            let (subscriber, record) = recorder(demand: .unlimited)
            center.ocombine.publisher(for: name).subscribe(subscriber)

            center.post(name: name, object: nil)
            let subscription = try #require(record.subscription)
            subscription.cancel()
            subscription.cancel()
            center.post(name: name, object: nil)
            #expect(record.values.count == 1)
        }

        @Test
        func `the subscription holds the center until it is cancelled`() throws {
            let (subscriber, record) = recorder(demand: .unlimited)
            weak var released: NotificationCenter?
            do {
                let center = NotificationCenter()
                released = center
                center.ocombine.publisher(for: name).subscribe(subscriber)
            }
            #expect(released != nil)
            try #require(record.subscription).cancel()
            #expect(released == nil)
        }

        @Test
        func `publishers are equal when center, name and object are`() {
            let center = NotificationCenter()
            let object = Object()
            let publisher = center.ocombine.publisher(for: name, object: object)

            #expect(publisher == center.ocombine.publisher(for: name, object: object))
            #expect(
                center.ocombine.publisher(for: name) == center.ocombine.publisher(for: name)
            )
            #expect(publisher != center.ocombine.publisher(for: name))
            #expect(publisher != center.ocombine.publisher(for: name, object: Object()))
            #expect(
                publisher
                    != center.ocombine.publisher(for: Notification.Name("another"), object: object)
            )
            #expect(
                publisher != NotificationCenter().ocombine.publisher(for: name, object: object)
            )
        }
    }

    extension `NotificationCenter Tests` {
        fileprivate final class Record {
            var subscription: (any Subscription)?
            var values: [Notification] = []
        }

        fileprivate final class Object {}
    }
#endif
