import XCTest
@testable import MultiOutputControl

final class MediaKeySequenceTests: XCTestCase {
    func testNormalOutputFallsThroughAndUnrelatedKeysAreNotHandled() {
        var sequence = MediaKeySequence()
        XCTAssertFalse(sequence.handle(key: 0, state: 10, repeated: false) { _ in false })
        XCTAssertFalse(sequence.handle(key: 0, state: 11, repeated: false) { _ in XCTFail("release must not write"); return true })
        XCTAssertFalse(sequence.handle(key: 16, state: 10, repeated: false) { _ in XCTFail("unrelated key"); return true })
    }
    func testVolumeRepeatAndReleaseApplyExactlyOncePerDown() {
        var sequence = MediaKeySequence()
        var writes = 0
        XCTAssertTrue(sequence.handle(key: 1, state: 10, repeated: false) { _ in writes += 1; return true })
        XCTAssertTrue(sequence.handle(key: 1, state: 10, repeated: true) { _ in writes += 1; return true })
        XCTAssertTrue(sequence.handle(key: 1, state: 11, repeated: false) { _ in writes += 1; return true })
        XCTAssertEqual(writes, 2)
    }
    func testHeldMuteDoesNotToggleRepeatedlyAndFailureFallsThrough() {
        var sequence = MediaKeySequence()
        var writes = 0
        XCTAssertTrue(sequence.handle(key: 7, state: 10, repeated: false) { _ in writes += 1; return true })
        XCTAssertTrue(sequence.handle(key: 7, state: 10, repeated: true) { _ in writes += 1; return true })
        XCTAssertTrue(sequence.handle(key: 7, state: 11, repeated: false) { _ in writes += 1; return true })
        XCTAssertEqual(writes, 1)
        XCTAssertTrue(sequence.handle(key: 0, state: 10, repeated: false) { _ in true })
        XCTAssertFalse(sequence.handle(key: 0, state: 10, repeated: true) { _ in false })
        XCTAssertFalse(sequence.handle(key: 0, state: 11, repeated: false) { _ in XCTFail(); return true })
    }
}
