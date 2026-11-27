import XCTest
@testable import AudioHardware

final class GroupVolumeModelTests: XCTestCase {
    func testRatiosBalanceAndMuteSurviveZeroReadback() {
        var model = GroupVolumeModel()
        model.synchronize(["a": [1: 0.8, 2: 0.6], "b": [0: 0.4]])
        model.setMaster(0.4)
        XCTAssertEqual(model.targets["a"]![1]!, 0.4, accuracy: 0.00001)
        XCTAssertEqual(model.targets["a"]![2]!, 0.3, accuracy: 0.00001)
        XCTAssertEqual(model.targets["b"]![0]!, 0.2, accuracy: 0.00001)
        model.toggleMute()
        model.synchronize(["a": [1: 0, 2: 0], "b": [0: 0]])
        model.toggleMute()
        XCTAssertEqual(model.master, 0.4)
        XCTAssertEqual(model.targets["b"]![0]!, 0.2, accuracy: 0.00001)
    }
    func testMembershipAndExternalChangeRebaseWithoutJump() {
        var model = GroupVolumeModel()
        model.synchronize(["a": [0: 0.8], "b": [0: 0.4]])
        model.setMaster(0.5)
        let externallyEdited: [String: [UInt32: Double]] = ["a": [0: 0.5], "b": [0: 0.7]]
        model.synchronize(externallyEdited)
        XCTAssertEqual(model.targets, externallyEdited)
        model.synchronize(["b": [0: 0.7]])
        XCTAssertEqual(model.targets, ["b": [0: 0.7]])
    }
    func testZeroStartLimitsAndInvalidInput() {
        var model = GroupVolumeModel()
        model.synchronize(["a": [0: 0], "b": [0: 0]])
        model.setMaster(0.0625)
        XCTAssertEqual(model.targets["a"]![0], 0.0625)
        model.setMaster(5)
        XCTAssertEqual(model.master, 1)
        model.setMaster(.nan)
        XCTAssertEqual(model.master, 1)
        model.setMaster(-1)
        XCTAssertEqual(model.master, 0)
    }
    func testHardwareRoundingDoesNotDriftRatiosOnEveryStep() {
        var model = GroupVolumeModel()
        model.synchronize(["a": [0: 1], "b": [0: 0.44]])
        model.setMaster(0.9375)
        model.synchronize(["a": [0: 0.9375], "b": [0: 0.41]])
        model.setMaster(1)
        XCTAssertEqual(model.targets["b"]![0]!, 0.44, accuracy: 0.00001)
    }

    func testMembershipChangeDuringMuteRetainsRemainingGains() {
        var model = GroupVolumeModel()
        model.synchronize(["a": [0: 1], "b": [0: 0.4]])
        model.toggleMute()
        model.synchronize(["b": [0: 0], "new": [0: 0]])
        model.toggleMute()
        XCTAssertEqual(model.targets["b"]![0]!, 0.4, accuracy: 0.00001)
        XCTAssertEqual(model.targets["new"]![0]!, 0)
    }

}
