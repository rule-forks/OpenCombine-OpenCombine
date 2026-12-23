#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public struct Zip3<
        UpstreamA: Publisher,
        UpstreamB: Publisher,
        UpstreamC: Publisher
    >: Publisher
    where
        UpstreamA.Failure == UpstreamB.Failure,
        UpstreamB.Failure == UpstreamC.Failure
    {
        public let a: UpstreamA

        public let b: UpstreamB

        public let c: UpstreamC

        public init(_ a: UpstreamA, _ b: UpstreamB, _ c: UpstreamC) {
            self.a = a
            self.b = b
            self.c = c
        }
    }
}

extension Publishers.Zip3 {
    public typealias Output = (UpstreamA.Output, UpstreamB.Output, UpstreamC.Output)

    public typealias Failure = UpstreamA.Failure

    public func receive<Downstream>(subscriber: Downstream)
    where
        Downstream: Subscriber,
        UpstreamC.Failure == Downstream.Failure,
        Downstream.Input == (UpstreamA.Output, UpstreamB.Output, UpstreamC.Output)
    {
        _ = Inner<Downstream>(downstream: subscriber, a, b, c)
    }
}
