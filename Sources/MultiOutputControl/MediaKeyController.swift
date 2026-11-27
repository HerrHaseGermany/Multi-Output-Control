import AppKit
import Combine
@preconcurrency import ApplicationServices

@MainActor
final class MediaKeyController: ObservableObject {
    @Published private(set) var status = "Keyboard control is starting…" { didSet { writeDiagnostics() } }
    private var handledEvents = 0
    @Published private(set) var running = false
    @Published var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: "mediaKeysEnabled")
            restart()
        }
    }
    var handleKey: ((Int) -> Bool)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var sequence = MediaKeySequence()
    private var observers: [NSObjectProtocol] = []

    init() {
        enabled = UserDefaults.standard.object(forKey: "mediaKeysEnabled") as? Bool ?? true
        restart()
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.restart() }
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.restart() }
        })
    }

    func restart() {
        stop()
        guard enabled else { status = "Volume keys are handled by macOS"; return }
        // An active tap can suppress keys, so require Accessibility rather than treating
        // a successfully created passive port as sufficient permission evidence.
        guard AXIsProcessTrusted() else {
            status = "Enable Accessibility to use the volume keys"
            return
        }
        let mask = CGEventMask(1) << NSEvent.EventType.systemDefined.rawValue
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                eventsOfInterest: mask, callback: { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            // Source is attached exclusively to the main run loop below.
            let suppressed = MainActor.assumeIsolated {
                let controller = Unmanaged<MediaKeyController>.fromOpaque(context).takeUnretainedValue()
                return controller.receive(type: type, event: event)
            }
            return suppressed ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap, let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else {
            status = "Keyboard access unavailable. Check Accessibility and Input Monitoring, then retry."
            return
        }
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        running = CGEvent.tapIsEnabled(tap: tap)
        status = running ? "Volume keys ready for Multi-Output Devices" : "Keyboard control unavailable"
    }

    func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openPrivacy("Accessibility")
    }

    func openPrivacy(_ pane: String) {
        guard ["Accessibility", "ListenEvent"].contains(pane),
              let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }

    private func writeDiagnostics() {
        let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/MultiOutputControl")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let report = "Status: \(status)\nAccessibility: \(AXIsProcessTrusted())\nInput Monitoring: \(CGPreflightListenEventAccess())\nTap running: \(running)\nHandled volume events: \(handledEvents)\n"
        try? report.write(to: directory.appendingPathComponent("keyboard-status.txt"), atomically: true, encoding: .utf8)
    }

    private func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        running = false
        sequence.reset()
    }

    private func receive(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            running = false
            status = "Keyboard control interrupted; retrying…"
            // Do not perform recovery synchronously inside a disabled tap callback.
            Task { @MainActor [weak self] in self?.restart() }
            return false
        }
        guard enabled, AXIsProcessTrusted(),
              type.rawValue == NSEvent.EventType.systemDefined.rawValue,
              let ns = NSEvent(cgEvent: event), ns.subtype.rawValue == 8 else {
            return false
        }
        let key = (ns.data1 >> 16) & 0xffff
        let state = (ns.data1 >> 8) & 0xff
        let repeated = (ns.data1 & 1) != 0
        return sequence.handle(key: key, state: state, repeated: repeated) { key in
            guard handleKey?(key) == true else { return false }
            handledEvents += 1
            writeDiagnostics()
            return true
        }
    }
}
