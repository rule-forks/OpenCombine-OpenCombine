#if canImport(COpenCombineHelpers)
    import COpenCombineHelpers
#endif

extension Publishers {

    public enum PrefetchStrategy {

        case keepFull

        case byRequest
    }
}

extension Publishers.PrefetchStrategy: Equatable {}

extension Publishers.PrefetchStrategy: Hashable {}
