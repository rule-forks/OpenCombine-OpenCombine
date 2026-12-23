#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public enum BufferingStrategy<Failure: Swift.Error> {

        case dropNewest

        case dropOldest

        case customError(() -> Failure)
    }
}
