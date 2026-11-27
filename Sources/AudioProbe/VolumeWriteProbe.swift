import AudioHardware
import CoreAudio
import Foundation

/// Explicit, reversible live test. Never runs during ordinary discovery.
func verifyMemberVolumes(audio: CoreAudioService) throws {
    let initial = try audio.devices()
    guard let group = initial.first(where: { $0.objectID == audio.defaultOutputID() }), group.isMultiOutput else {
        throw HALError.unavailable
    }
    let members = initial.filter { group.memberUIDs.contains($0.id) && group.activeMemberIDs.contains($0.objectID) }
    guard !members.isEmpty else { throw HALError.unavailable }
    for member in members {
        guard member.canSetVolume else {
            print("SKIP \(member.name): no writable scalar control")
            continue
        }
        guard audio.defaultOutputID() == group.objectID else { throw HALError.unavailable }
        print("TEST \(member.name)")
        var changed = [VolumeChannel]()
        var failure: Error?
        do {
            // Lower each channel by exactly 0.01, retaining its initial balance.
            for channel in member.volumes {
                changed.append(channel)
                try writeElement(audio: audio, uid: member.id, element: channel.element, value: max(0, channel.value - 0.01))
            }
            Thread.sleep(forTimeInterval: 0.3)
            guard let current = try audio.devices().first(where: { $0.id == member.id }) else { throw HALError.unavailable }
            for channel in member.volumes {
                let expected = max(0, channel.value - 0.01)
                guard let actual = current.volumes.first(where: { $0.element == channel.element })?.value,
                      abs(actual - expected) <= 0.009 else { throw HALError.unavailable }
                print("  element \(channel.element): before=\(channel.value), requested=\(expected), readback=\(actual)")
            }
        } catch { failure = error }
        // Restore even when a write or readback failed. Resolve UID again for each write.
        for channel in changed {
            do { try writeElement(audio: audio, uid: member.id, element: channel.element, value: channel.value) }
            catch { print("RESTORE FAILED \(member.name), element \(channel.element): \(error)"); failure = error }
        }
        Thread.sleep(forTimeInterval: 0.3)
        guard let restored = try audio.devices().first(where: { $0.id == member.id }) else { throw HALError.unavailable }
        for channel in member.volumes {
            guard let actual = restored.volumes.first(where: { $0.element == channel.element })?.value,
                  abs(actual - channel.value) < 0.0001 else { throw HALError.unavailable }
            print("  restored element \(channel.element)=\(actual)")
        }
        if let failure { throw failure }
        print("PASS \(member.name)")
    }
    let final = try audio.devices()
    guard audio.defaultOutputID() == group.objectID,
          let currentGroup = final.first(where: { $0.id == group.id }),
          currentGroup.memberUIDs == group.memberUIDs,
          currentGroup.activeMemberIDs == group.activeMemberIDs else { throw HALError.unavailable }
    for original in initial {
        guard let current = final.first(where: { $0.id == original.id }), current.isMuted == original.isMuted else {
            throw HALError.unavailable
        }
        for channel in original.volumes {
            guard let actual = current.volumes.first(where: { $0.element == channel.element })?.value,
                  abs(actual - channel.value) < 0.0001 else { throw HALError.unavailable }
        }
    }
    print("PASS: all initial levels and mute states restored; default output and group membership unchanged.")
}

private func writeElement(audio: CoreAudioService, uid: String, element: UInt32, value: Float32) throws {
    guard let device = try audio.devices().first(where: { $0.id == uid }) else { throw HALError.unavailable }
    var address = audio.address(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput, element: element)
    guard audio.writable(device.objectID, address) else { throw HALError.unavailable }
    var value = value
    let status = AudioObjectSetPropertyData(device.objectID, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
    guard status == noErr else { throw HALError.status(status) }
}
