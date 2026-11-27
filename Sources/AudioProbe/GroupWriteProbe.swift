import AudioHardware
import Foundation

func verifyGroupVolume(audio: CoreAudioService) throws {
    let initial = try audio.devices()
    guard let group = initial.first(where: { $0.objectID == audio.defaultOutputID() }), group.isMultiOutput else { throw HALError.unavailable }
    let members = initial.filter { group.activeMemberIDs.contains($0.objectID) && group.memberUIDs.contains($0.id) && $0.canSetVolume }
    let original = Dictionary(uniqueKeysWithValues: members.map { device in
        (device.id, Dictionary(uniqueKeysWithValues: device.volumes.map { ($0.element, Double($0.value)) }))
    })
    guard !original.isEmpty else { throw HALError.unavailable }
    func check(_ expected: [String: [UInt32: Double]], tolerance: Double = 0.0051) throws {
        Thread.sleep(forTimeInterval: 0.25) // HAL/Bluetooth readback can settle asynchronously.
        let current = try audio.devices()
        for (uid, levels) in expected {
            guard let member = current.first(where: { $0.id == uid }) else { throw HALError.unavailable }
            for (element, value) in levels {
                guard let actual = member.volumes.first(where: { $0.element == element })?.value else { throw HALError.unavailable }
                print("  \(member.name) / \(element): expected=\(value), readback=\(actual)")
                guard abs(Double(actual) - value) <= tolerance else { throw HALError.unavailable }
            }
        }
    }
    var failure: Error?
    do {
        var model = GroupVolumeModel()
        model.synchronize(original)
        model.setMaster(max(0, model.master - 1.0 / 16))
        let start = Date()
        try audio.applyGroupVolumes(groupUID: group.id, levels: model.targets)
        print("Group write elapsed: \(Date().timeIntervalSince(start)) seconds")
        try check(model.targets)
        print("PASS: master down preserves all member/channel ratios")
        model.toggleMute()
        try audio.applyGroupVolumes(groupUID: group.id, levels: model.targets)
        try check(model.targets)
        print("PASS: group mute sets included levels to zero")
        model.synchronize(model.targets)
        model.toggleMute()
        try audio.applyGroupVolumes(groupUID: group.id, levels: model.targets)
        try check(model.targets)
        print("PASS: unmute restores relative levels")
        try audio.applyGroupVolumes(groupUID: group.id, levels: original)
        if let excluded = members.last, members.count > 1 {
            let included = original.filter { $0.key != excluded.id }
            model = GroupVolumeModel()
            model.synchronize(included)
            model.setMaster(max(0, model.master - 1.0 / 16))
            try audio.applyGroupVolumes(groupUID: group.id, levels: model.targets)
            try check(model.targets.merging([excluded.id: original[excluded.id]!]) { _, last in last })
            print("PASS: excluded \(excluded.name) remains unchanged")
        }
    } catch { failure = error }
    try audio.applyGroupVolumes(groupUID: group.id, levels: original)
    try check(original, tolerance: 0.0001)
    guard audio.defaultOutputID() == group.objectID else { throw HALError.unavailable }
    let final = try audio.devices()
    for before in initial {
        guard let after = final.first(where: { $0.id == before.id }), before.isMuted == after.isMuted,
              before.memberUIDs == after.memberUIDs, before.activeMemberIDs == after.activeMemberIDs else { throw HALError.unavailable }
        for channel in before.volumes {
            guard let value = after.volumes.first(where: { $0.element == channel.element })?.value,
                  abs(value - channel.value) < 0.0001 else { throw HALError.unavailable }
        }
    }
    print("PASS: all initial levels, mute states, routing and membership restored/unchanged")
    if let failure { throw failure }
}
