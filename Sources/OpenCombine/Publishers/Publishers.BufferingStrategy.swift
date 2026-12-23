#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

extension Publishers {

    public enum BufferingStrategy<Failure: Swift.Error> {

        case dropNewest

        case dropOldest

        case customError(() -> Failure)
    }
}
