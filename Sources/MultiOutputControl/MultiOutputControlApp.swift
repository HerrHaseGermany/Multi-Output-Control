import SwiftUI

@main
struct MultiOutputControlApp: App {
    @StateObject private var manager = AudioDeviceManager()
    private let menuBarIcon: NSImage = {
        let icon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
            .flatMap { NSImage(contentsOf: $0) }
            ?? NSImage(systemSymbolName: "speaker.wave.2", accessibilityDescription: "Multi Output Control")
            ?? NSImage(size: NSSize(width: 18, height: 18))
        icon.size = NSSize(width: 18, height: 18)
        icon.isTemplate = false
        return icon
    }()
    var body: some Scene {
        MenuBarExtra(isInserted: Binding(
            get: { manager.activeDevice?.isMultiOutput == true },
            // Visibility follows the current default output, not a saved user toggle.
            set: { _ in }
        )) {
            MenuBarView(manager: manager)
        } label: {
            Image(nsImage: menuBarIcon)
                .renderingMode(.original)
                .accessibilityLabel("Multi Output Control")
                .help("Multi Output Control")
        }
        .menuBarExtraStyle(.window)
        Settings {
            VStack(alignment: .leading, spacing: 16) {
                Text("Multi Output Control").font(.title2.bold())
                LaunchAtLoginView(service: manager.launchAtLogin)
                Divider()
                KeyboardSettingsView(keys: manager.mediaKeys)
                Text("Master volume preserves the relative levels of included outputs. Individual edits and membership changes rebase the master without changing device levels. Mute sets included channel levels to zero and restores them on the next mute press.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Open Audio MIDI Setup") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Audio MIDI Setup.app"))
                }

            }
            .padding(24).frame(width: 410)
            .background(SettingsWindowActivationView())
        }
    }
}
