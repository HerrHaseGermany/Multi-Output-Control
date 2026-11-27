import AppKit
import AudioHardware
import Combine
import CoreAudio

@MainActor
final class AudioDeviceManager: ObservableObject {
    @Published private(set) var devices: [AudioDevice] = []
    @Published private(set) var activeID: AudioObjectID = 0
    @Published var errorMessage: String?
    @Published private(set) var masterVolume: Double = 0
    @Published private(set) var canControlGroup = false
    @Published private(set) var excludedUIDs: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "excludedDeviceUIDs") ?? [])
    let mediaKeys = MediaKeyController()
    let launchAtLogin = LaunchAtLoginService()
    private let volumeHUD = VolumeHUDController()
    private var groupModel = GroupVolumeModel()
    private var groupUID: String?
    private let service = CoreAudioService()
    private var listeners: [(AudioObjectID, AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var pendingRefresh: Task<Void, Never>?

    var activeDevice: AudioDevice? { devices.first { $0.objectID == activeID } }
    var displayedDevices: [AudioDevice] {
        guard let active = activeDevice else { return [] }
        if active.isMultiOutput {
            return devices.filter { active.memberUIDs.contains($0.id) }
        }
        return [active]
    }

    init() {
        mediaKeys.handleKey = { [weak self] key in self?.handleMediaKey(key) ?? false }
        refresh()
        if CommandLine.arguments.contains("--request-keyboard-access") { mediaKeys.requestAccess() }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            workspaceObservers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            })
        }
    }

    func refresh() {
        removeListeners()
        do {
            devices = try service.devices()
            activeID = service.defaultOutputID()
            synchronizeGroup()
        } catch {
            devices = []
            activeID = 0
            canControlGroup = false
            errorMessage = error.localizedDescription
        }
        listen(AudioObjectID(kAudioObjectSystemObject), service.address(kAudioHardwarePropertyDevices))
        listen(AudioObjectID(kAudioObjectSystemObject), service.address(kAudioHardwarePropertyDefaultOutputDevice))
        listen(AudioObjectID(kAudioObjectSystemObject), service.address(kAudioHardwarePropertyServiceRestarted))
        for device in devices {
            for selector in [kAudioAggregateDevicePropertyComposition, kAudioAggregateDevicePropertyActiveSubDeviceList,
                             kAudioAggregateDevicePropertyFullSubDeviceList, kAudioObjectPropertyName,
                             kAudioDevicePropertyDeviceIsAlive] {
                listen(device.objectID, service.address(selector))
            }
            listen(device.objectID, service.address(kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeOutput))
            for element in Set([UInt32(0)] + device.volumes.map(\.element)) {
                for selector in [kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyMute] {
                    listen(device.objectID, service.address(selector, scope: kAudioDevicePropertyScopeOutput, element: element))
                }
            }
        }
    }

    func setVolume(_ value: Double, for uid: String) {
        do { try service.setVolume(uid: uid, value: value) }
        catch { errorMessage = error.localizedDescription }
        scheduleRefresh()
    }

    func isIncluded(_ uid: String) -> Bool { !excludedUIDs.contains(uid) }

    func setIncluded(_ included: Bool, uid: String) {
        if included { excludedUIDs.remove(uid) } else { excludedUIDs.insert(uid) }
        UserDefaults.standard.set(Array(excludedUIDs), forKey: "excludedDeviceUIDs")
        synchronizeGroup() // Rebase without writing to the devices.
    }

    private func synchronizeGroup() {
        guard let active = activeDevice, active.isMultiOutput else {
            groupUID = nil
            groupModel = GroupVolumeModel()
            canControlGroup = false
            masterVolume = 0
            return
        }
        if groupUID != active.id {
            groupModel = GroupVolumeModel()
            groupUID = active.id
        }
        let members = devices.filter {
            active.memberUIDs.contains($0.id) && active.activeMemberIDs.contains($0.objectID) &&
            isIncluded($0.id) && $0.canSetVolume
        }
        let levels = Dictionary(uniqueKeysWithValues: members.map { device in
            (device.id, Dictionary(uniqueKeysWithValues: device.volumes.map { ($0.element, Double($0.value)) }))
        })
        groupModel.synchronize(levels)
        masterVolume = groupModel.master
        canControlGroup = !members.isEmpty
    }

    @discardableResult
    func changeMaster(_ value: Double? = nil, mute: Bool = false, delta: Double = 0) -> Bool {
        do {
            // Fresh inventory on every press prevents stale cached output selection from capturing keys.
            devices = try service.devices()
            activeID = service.defaultOutputID()
            synchronizeGroup()
            guard canControlGroup, let groupUID else { return false }
            var next = groupModel
            if mute { next.toggleMute() } else { next.setMaster(value ?? (next.master + delta)) }
            try service.applyGroupVolumes(groupUID: groupUID, levels: next.targets)
            groupModel = next
            masterVolume = next.master
            scheduleRefresh()
            return true
        } catch {
            errorMessage = error.localizedDescription
            canControlGroup = false
            scheduleRefresh()
            return false
        }
    }

    private func handleMediaKey(_ key: Int) -> Bool {
        let handled: Bool
        switch key {
        case 0: handled = changeMaster(delta: 1.0 / 16)
        case 1: handled = changeMaster(delta: -1.0 / 16)
        case 7: handled = changeMaster(mute: true)
        default: return false
        }
        if handled {
            // Present after the tap callback returns; rendering must not delay key handling.
            Task { @MainActor [weak self] in
                guard let self else { return }
                volumeHUD.show(volume: masterVolume)
            }
        }
        return handled
    }

    private func scheduleRefresh() {
        pendingRefresh?.cancel()
        pendingRefresh = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    private func listen(_ id: AudioObjectID, _ address: AudioObjectPropertyAddress) {
        var a = address
        guard AudioObjectHasProperty(id, &a) else { return }
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in self?.scheduleRefresh() }
        }
        if AudioObjectAddPropertyListenerBlock(id, &a, .main, block) == noErr {
            listeners.append((id, address, block))
        }
    }

    private func removeListeners() {
        for (id, address, block) in listeners {
            var a = address
            AudioObjectRemovePropertyListenerBlock(id, &a, .main, block)
        }
        listeners.removeAll()
    }
}
