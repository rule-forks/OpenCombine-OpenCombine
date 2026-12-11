internal enum PartialCompletion<Value, Failure: Swift.Error> {

    case `continue`(Value)

    case finished

    case failure(Failure)
}

extension PartialCompletion where Value == Void {

    internal static var `continue`: PartialCompletion { return .continue(()) }
}
