internal enum ConduitList<Output, Failure: Swift.Error> {
    case empty
    case single(ConduitBase<Output, Failure>)
    case many(Set<ConduitBase<Output, Failure>>)
}

extension ConduitList: HasDefaultValue {
    init() {
        self = .empty
    }
}

extension ConduitList {
    internal mutating func insert(_ conduit: ConduitBase<Output, Failure>) {
        switch self {
        case .empty:
            self = .single(conduit)

        case .single(conduit):
            break

        case .single(let existingConduit):
            self = .many([existingConduit, conduit])

        case .many(var set):
            set.insert(conduit)
            self = .many(set)
        }
    }

    internal func forEach<E: Swift.Error>(
        _ body: (ConduitBase<Output, Failure>) throws(E) -> Void
    ) throws(E) {
        switch self {
        case .empty:
            break

        case .single(let conduit):
            try body(conduit)

        case .many(let set):
            for conduit in set { try body(conduit) }
        }
    }

    internal mutating func remove(_ conduit: ConduitBase<Output, Failure>) {
        switch self {
        case .single(conduit):
            self = .empty

        case .empty, .single:
            break

        case .many(var set):
            set.remove(conduit)
            self = .many(set)
        }
    }
}
