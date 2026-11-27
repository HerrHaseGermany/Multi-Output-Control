import AudioHardware
import AppKit
import CoreAudio

let audio = CoreAudioService()
let active = audio.defaultOutputID()
print("Default output ID: \(active)")
do {
    for device in try audio.devices() {
        print("\(device.objectID == active ? "*" : " ") \(device.name) [\(device.id)]")
        if !device.memberUIDs.isEmpty {
            print("  Composition: \(String(describing: audio.object(device.objectID, kAudioAggregateDevicePropertyComposition)))")
        }
        print("  Multi-output: \(device.isMultiOutput); members: \(device.memberUIDs); active IDs: \(device.activeMemberIDs)")
        print("  Volume: \(device.volume.map { String(format: "%.3f", $0) } ?? "unavailable"); writable: \(device.canSetVolume); mute elements: \(device.muteElements)")
        for channel in device.volumes { print("  Element \(channel.element): \(channel.value), writable=\(channel.writable)") }
    }
} catch { print(error.localizedDescription); exit(1) }
print("Input Monitoring preflight: \(CGPreflightListenEventAccess())")
print("Accessibility trusted: \(AXIsProcessTrusted())")
// Passive probe only: never suppress, post or modify events and never request consent.
if CommandLine.arguments.contains("--media-keys") {
    let mask = CGEventMask(1) << NSEvent.EventType.systemDefined.rawValue
    if let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                  options: .listenOnly, eventsOfInterest: mask, callback: { _, type, event, _ in
        if type.rawValue == NSEvent.EventType.systemDefined.rawValue, let ns = NSEvent(cgEvent: event), ns.subtype.rawValue == 8 {
            let key = (ns.data1 >> 16) & 0xffff
            if [0, 1, 7].contains(key) {
                print("Media key=\(key) state=\((ns.data1 >> 8) & 0xff) repeat=\(ns.data1 & 1)")
            }
        }
        return Unmanaged.passUnretained(event)
    }, userInfo: nil) {
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)!
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        print("Passive media-key tap created. Listening for 15 seconds; press volume keys.")
        CFRunLoopRunInMode(.defaultMode, 15, false)
        CFMachPortInvalidate(tap)
    } else {
        print("Passive tap creation denied. Real key delivery remains unverified.")
    }
}
if CommandLine.arguments.contains("--verify-member-volumes") {
    do { try verifyMemberVolumes(audio: audio) }
    catch { print("Volume verification failed: \(error)"); exit(1) }
}
if CommandLine.arguments.contains("--verify-group-volume") {
    do { try verifyGroupVolume(audio: audio) }
    catch { print("Group verification failed: \(error)"); exit(1) }
}
