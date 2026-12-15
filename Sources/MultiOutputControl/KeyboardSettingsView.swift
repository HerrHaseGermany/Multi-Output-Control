import SwiftUI

struct KeyboardSettingsView: View {
    @ObservedObject var keys: MediaKeyController
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Use volume keys for Multi-Output Devices", isOn: $keys.enabled)
            Label(keys.status, systemImage: keys.running ? "keyboard" : "lock")
                .font(.callout).foregroundStyle(.secondary)
            if keys.enabled && !keys.running {
                Text("Allow Multi Output Control in System Settings → Privacy & Security → Accessibility. This lets the app handle volume keys only while a controllable Multi-Output Device is selected.")
                    .font(.callout)
                HStack {
                    Button("Enable Accessibility…") { keys.requestAccess() }
                    Button("Retry") { keys.restart() }
                }
                Button("Open Input Monitoring…") { keys.openPrivacy("ListenEvent") }
                    .font(.callout)
            }
            Text("Use the speaker keys (usually F10/F11/F12). If your keyboard uses standard function keys, hold Fn. Normal audio outputs keep macOS keyboard control.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct MasterVolumeView: View {
    @ObservedObject var manager: AudioDeviceManager
    @State private var level = 0.0
    @State private var dragging = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Master volume").font(.subheadline)
                Spacer()
                Text((dragging ? level : manager.masterVolume).formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit().font(.callout)
            }
            HStack {
                Button { manager.changeMaster(mute: true) } label: {
                    Image(systemName: manager.masterVolume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                }.buttonStyle(.plain).help("Mute or restore the included outputs")
                Slider(value: Binding(
                    get: { level },
                    set: { value in
                        level = value
                        manager.changeMaster(value)
                    }
                ), in: 0...1, onEditingChanged: { dragging = $0 })
                .accessibilityLabel("Master volume")
            }.disabled(!manager.canControlGroup)
            if !manager.canControlGroup {
                Text("Include a connected output with software volume control.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .onAppear { level = manager.masterVolume }
        .onChange(of: manager.masterVolume) { _, value in if !dragging { level = value } }
    }
}
