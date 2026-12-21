import Testing
@testable import DropBar

@Test func countsGIFFrames() {
    #expect(GIFConverter.frameCount(for: 0) == 1)
    #expect(GIFConverter.frameCount(for: 2) == 20)
    #expect(GIFConverter.frameCount(for: 2.01) == 21)
}