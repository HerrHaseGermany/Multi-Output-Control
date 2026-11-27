import CoreAudio
import Foundation

public struct VolumeChannel: Sendable {
    public let element: UInt32
    public let value: Float32
    public let writable: Bool
}

public struct AudioDevice: Identifiable, Sendable {
    public let id: String // Persistent Core Audio UID.
    public let objectID: AudioObjectID
    public let name: String
    public let isMultiOutput: Bool
    public let memberUIDs: [String]
    public let activeMemberIDs: [AudioObjectID]
    public let volumes: [VolumeChannel]
    public let muteElements: [UInt32]
    public let isMuted: Bool
    public var volume: Double? {
        guard !volumes.isEmpty else { return nil }
        return Double(volumes.map(\.value).reduce(0, +)) / Double(volumes.count)
    }
    public var canSetVolume: Bool { !volumes.isEmpty && volumes.allSatisfy(\.writable) }
}

public enum HALError: Error, LocalizedError {
    case status(OSStatus)
    case unavailable
    public var errorDescription: String? {
        switch self {
        case .status(let code): "Core Audio returned error \(code). Refresh the device list and try again."
        case .unavailable: "This device no longer supports the requested control."
        }
    }
}

public struct CoreAudioService {
    public init() {}
    public func address(_ selector: AudioObjectPropertySelector,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                        element: UInt32 = kAudioObjectPropertyElementMain) -> AudioObjectPropertyAddress {
        .init(mSelector: selector, mScope: scope, mElement: element)
    }
    public func read<T>(_ id: AudioObjectID, _ address: AudioObjectPropertyAddress, into value: inout T) -> Bool {
        var address = address
        var size = UInt32(MemoryLayout<T>.size)
        return withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0) == noErr
        }
    }
    public func object(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> AnyObject? {
        // HAL's CF-valued properties return a retained object (see AudioHardware.h).
        var value: Unmanaged<CFTypeRef>?
        guard read(id, address(selector), into: &value) else { return nil }
        return value?.takeRetainedValue()
    }
    public func ids(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector,
                    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) throws -> [AudioObjectID] {
        var a = address(selector, scope: scope)
        var size: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size)
        guard status == noErr else { throw HALError.status(status) }
        guard size > 0 else { return [] }
        var result = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        status = result.withUnsafeMutableBytes { AudioObjectGetPropertyData(id, &a, 0, nil, &size, $0.baseAddress!) }
        guard status == noErr else { throw HALError.status(status) }
        return Array(result.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }
    public func writable(_ id: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        var a = address
        var settable: DarwinBoolean = false
        return AudioObjectHasProperty(id, &a) &&
            AudioObjectIsPropertySettable(id, &a, &settable) == noErr && settable.boolValue
    }
    public func defaultOutputID() -> AudioObjectID {
        var id = AudioObjectID(kAudioObjectUnknown)
        _ = read(AudioObjectID(kAudioObjectSystemObject), address(kAudioHardwarePropertyDefaultOutputDevice), into: &id)
        return id
    }
    public func devices() throws -> [AudioDevice] {
        try ids(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices).compactMap(device)
    }
    public func device(_ id: AudioObjectID) -> AudioDevice? {
        guard let streams = try? ids(id, kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeOutput),
              !streams.isEmpty,
              let uid = object(id, kAudioDevicePropertyDeviceUID) as? String else { return nil }
        let name = object(id, kAudioObjectPropertyName) as? String ?? uid
        let composition = object(id, kAudioAggregateDevicePropertyComposition) as? [String: Any]
        let stacked = (composition?[kAudioAggregateDeviceIsStackedKey] as? NSNumber)?.boolValue
        // Audio MIDI Setup creates Multi-Output Devices with stacked = 1.
        // Verified on local hardware; the SDK header describes the opposite.
        let multi = stacked == true
        let members = object(id, kAudioAggregateDevicePropertyFullSubDeviceList) as? [String] ?? []
        let active = (try? ids(id, kAudioAggregateDevicePropertyActiveSubDeviceList)) ?? []
        var channels = [VolumeChannel]()
        var main: Float32 = 0
        let mainAddress = address(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput)
        if read(id, mainAddress, into: &main) {
            channels = [.init(element: 0, value: main, writable: writable(id, mainAddress))]
        } else {
            // The stream configuration gives the exact output channel count.
            var a = address(kAudioDevicePropertyStreamConfiguration, scope: kAudioDevicePropertyScopeOutput)
            var size: UInt32 = 0
            if AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size) == noErr, size >= MemoryLayout<AudioBufferList>.size {
                let storage = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
                defer { storage.deallocate() }
                if AudioObjectGetPropertyData(id, &a, 0, nil, &size, storage) == noErr {
                    let count = UnsafeMutableAudioBufferListPointer(storage.assumingMemoryBound(to: AudioBufferList.self))
                        .reduce(UInt32(0)) { $0 + $1.mNumberChannels }
                    if count > 0 {
                        for element in 1...count {
                            var value: Float32 = 0
                            let a = address(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput, element: element)
                            if read(id, a, into: &value) {
                                channels.append(.init(element: element, value: value, writable: writable(id, a)))
                            }
                        }
                    }
                }
            }
        }
        var muteElements = [UInt32]()
        var muted = false
        for element in Set([UInt32(0)] + channels.map(\.element)).sorted() {
            let a = address(kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeOutput, element: element)
            var value: UInt32 = 0
            if read(id, a, into: &value) {
                muted = muted || value != 0
                if writable(id, a) { muteElements.append(element) }
                if element == 0 { break }
            }
        }
        return AudioDevice(id: uid, objectID: id, name: name, isMultiOutput: multi,
                           memberUIDs: members, activeMemberIDs: active, volumes: channels,
                           muteElements: muteElements, isMuted: muted)
    }
    public func setVolume(uid: String, value: Double) throws {
        guard value.isFinite, let device = try devices().first(where: { $0.id == uid }), device.canSetVolume else {
            throw HALError.unavailable
        }
        // Re-resolve UID immediately before writing; do not retain temporary device IDs.
        for channel in device.volumes {
            var a = address(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput, element: channel.element)
            var scalar = Float32(min(1, max(0, value)))
            let status = AudioObjectSetPropertyData(device.objectID, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &scalar)
            guard status == noErr else { throw HALError.status(status) }
        }
    }
    /// Writes a group plan while preserving channel balance; restores original values on failure.
    public func applyGroupVolumes(groupUID: String, levels: [String: [UInt32: Double]]) throws {
        let inventory = try devices()
        guard let group = inventory.first(where: { $0.id == groupUID }), group.isMultiOutput,
              defaultOutputID() == group.objectID, !levels.isEmpty else { throw HALError.unavailable }
        let members = inventory.filter { levels[$0.id] != nil }
        guard members.count == levels.count,
              members.allSatisfy({ group.memberUIDs.contains($0.id) && group.activeMemberIDs.contains($0.objectID) && $0.canSetVolume }) else {
            throw HALError.unavailable
        }
        for member in members {
            guard let targets = levels[member.id], Set(targets.keys) == Set(member.volumes.map(\.element)),
                  targets.values.allSatisfy({ $0.isFinite && (0...1).contains($0) }) else { throw HALError.unavailable }
        }
        var changed: [(String, UInt32, Float32)] = []
        do {
            for member in members {
                guard defaultOutputID() == group.objectID,
                      let currentGroup = device(group.objectID), currentGroup.id == groupUID,
                      currentGroup.memberUIDs.contains(member.id), currentGroup.activeMemberIDs.contains(member.objectID) else {
                    throw HALError.unavailable
                }
                for channel in member.volumes {
                    changed.append((member.id, channel.element, channel.value))
                    try setChannelVolume(uid: member.id, element: channel.element, value: Float32(levels[member.id]![channel.element]!))
                }
            }
        } catch {
            var failedRestores: [String] = []
            for (uid, element, value) in changed.reversed() {
                do { try setChannelVolume(uid: uid, element: element, value: value) }
                catch { failedRestores.append(uid) }
            }
            if !failedRestores.isEmpty {
                throw NSError(domain: "MultiOutputControl", code: 1, userInfo: [NSLocalizedDescriptionKey:
                    "An audio write failed and some previous levels could not be restored. Check connected devices."])
            }
            throw error
        }
    }

    public func setChannelVolume(uid: String, element: UInt32, value: Float32) throws {
        guard value.isFinite, let current = try devices().first(where: { $0.id == uid }) else { throw HALError.unavailable }
        var a = address(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput, element: element)
        guard writable(current.objectID, a) else { throw HALError.unavailable }
        var scalar = min(1, max(0, value))
        let status = AudioObjectSetPropertyData(current.objectID, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &scalar)
        guard status == noErr else { throw HALError.status(status) }
    }

}
