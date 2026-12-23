import OpenCombine
import Testing

@Suite
struct `AssertNoFailure Tests` {
    @Test
    func `the file it names by default is the whole path, as in OpenCombine`() {
        let publisher = Just(1).assertNoFailure()

        #expect("\(publisher.file)" == #filePath)
    }
}
