enum ZipChildState {
    case waitingForSubscription
    case active
    case finished
    case failed
    case canceled
}
