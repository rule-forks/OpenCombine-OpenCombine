#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Publishers {

    public struct Zip4<
        UpstreamA: Publisher,
        UpstreamB: Publisher,
        UpstreamC: Publisher,
        UpstreamD: Publisher
    >: Publisher
    where
        UpstreamA.Failure == UpstreamB.Failure,
        UpstreamB.Failure == UpstreamC.Failure,
        UpstreamC.Failure == UpstreamD.Failure
    {
        public let a: UpstreamA

        public let b: UpstreamB

        public let c: UpstreamC

        public let d: UpstreamD

        public init(_ a: UpstreamA, _ b: UpstreamB, _ c: UpstreamC, _ d: UpstreamD) {
            self.a = a
            self.b = b
            self.c = c
            self.d = d
        }
    }
}

extension Publishers.Zip4 {
    public typealias Output = (
        UpstreamA.Output,
        UpstreamB.Output,
        UpstreamC.Output,
        UpstreamD.Output
    )

    public typealias Failure = UpstreamA.Failure

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where
        UpstreamD.Failure == Downstream.Failure,
        Downstream.Input == (
            UpstreamA.Output,
            UpstreamB.Output,
            UpstreamC.Output,
            UpstreamD.Output
        )
    {
        _ = Inner<Downstream>(downstream: subscriber, a, b, c, d)
    }
}
