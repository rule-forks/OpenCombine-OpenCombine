#if swift(>=5.1)

    internal import Ownership

    extension Publisher where Failure == Never {

        public func assign(to published: inout Published<Output>.Publisher) {
            subscribe(PublishedSubscriber(published.subject))
        }
    }

    @available(swift, introduced: 5.1)
    @propertyWrapper
    public struct Published<Value> {
        private let box: Ownership.Mutable<Storage>

        public init(initialValue: Value) {
            self.init(wrappedValue: initialValue)
        }

        public init(wrappedValue: Value) {
            box = .init(.value(wrappedValue))
        }

        public var projectedValue: Publisher {
            mutating get {
                return getPublisher()
            }
            set {  // swiftlint:disable:this unused_setter_value
                switch storage {
                case .value(let value):
                    storage = .publisher(Publisher(value))

                case .publisher:
                    break
                }
            }
        }
        // swiftlint:disable let_var_whitespace
        @available(
            *,
            unavailable,
            message: """
                @Published is only available on properties of classes
                """
        )
        public var wrappedValue: Value {
            get { fatalError("@Published is only available on properties of classes") }
            set { fatalError("@Published is only available on properties of classes") }  // swiftlint:disable:this unused_setter_value
        }
        // swiftlint:enable let_var_whitespace

        public static subscript<EnclosingSelf: AnyObject>(
            _enclosingInstance object: EnclosingSelf,
            wrapped wrappedKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Value>,
            storage storageKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Published<Value>>
        ) -> Value {
            get {
                switch object[keyPath: storageKeyPath].storage {
                case .value(let value):
                    return value

                case .publisher(let publisher):
                    return publisher.subject.value
                }
            }
            set {
                switch object[keyPath: storageKeyPath].storage {
                case .value:
                    object[keyPath: storageKeyPath].storage = .publisher(Publisher(newValue))

                case .publisher(let publisher):
                    publisher.subject.value = newValue
                }
            }
        }
    }

    @available(swift, introduced: 5.1)
    extension Published {
        private var storage: Storage {
            get { box.value }
            nonmutating set { box.value = newValue }
        }

        internal var objectWillChange: ObservableObjectPublisher? {
            get {
                switch storage {
                case .value:
                    return nil

                case .publisher(let publisher):
                    return publisher.subject.objectWillChange
                }
            }
            nonmutating set {
                getPublisher().subject.objectWillChange = newValue
            }
        }

        internal func getPublisher() -> Publisher {
            switch storage {
            case .value(let value):
                let publisher = Publisher(value)
                storage = .publisher(publisher)
                return publisher

            case .publisher(let publisher):
                return publisher
            }
        }
    }

    @available(swift, introduced: 5.1)
    extension Published {
        private enum Storage {
            case value(Value)
            case publisher(Publisher)
        }
    }
#else

    @available(swift, introduced: 5.1)
    public typealias Published = Never

#endif
