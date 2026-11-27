import SwiftUI
import AudioHardware

struct MenuBarView: View {
    @Environment(\.openSettings) private var openSettings
    @State private var menuBarWindow = MenuBarWindowReference()
    @ObservedObject var manager: AudioDeviceManager
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "speaker.wave.2.fill")
                Text("Multi Output Control").font(.headline)
                Spacer()
                Button {
                    menuBarWindow.window?.close()
                    NSApplication.shared.activate()
                    openSettings()
                } label: {
                    Image(systemName: "gearshape")
                }.buttonStyle(.plain)
                    .help("Settings")
            }
            Divider()
            VStack(alignment: .leading, spacing: 5) {
                Text("ACTIVE OUTPUT").font(.caption).foregroundStyle(.secondary)
                HStack {
                    Text(manager.activeDevice?.name ?? "No output device").fontWeight(.medium)
                    Spacer()
                    if manager.activeDevice?.isMultiOutput == true {
                        Text("Multi-Output").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if manager.activeDevice?.isMultiOutput == true {
                MasterVolumeView(manager: manager)
                KeyboardSettingsView(keys: manager.mediaKeys)
                Divider()
                Text("Outputs").font(.subheadline).foregroundStyle(.secondary)
                if manager.displayedDevices.isEmpty {
                    Text("No connected output members are available.").foregroundStyle(.secondary)
                }
            }
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(manager.displayedDevices) { device in
                        VStack(alignment: .leading, spacing: 5) {
                            if manager.activeDevice?.isMultiOutput == true {
                                Toggle(isOn: Binding(
                                    get: { manager.isIncluded(device.id) },
                                    set: { manager.setIncluded($0, uid: device.id) }
                                )) {
                                    Text("Include in master volume")
                                        .foregroundStyle(manager.isIncluded(device.id) ? Color.primary : Color.secondary)
                                }
                                .font(.caption)
                                .disabled(!device.canSetVolume)
                            }
                            AudioDeviceRow(device: device) { manager.setVolume($0, for: device.id) }
                        }
                    }
                }.padding(.vertical, 2)
            }
            .frame(maxHeight: 300)
            .fixedSize(horizontal: false, vertical: true)
            if let active = manager.activeDevice, active.isMultiOutput {
                let offlineCount = active.memberUIDs.filter { uid in !manager.devices.contains { $0.id == uid } }.count
                if offlineCount > 0 {
                    Text("\(offlineCount) configured output(s) disconnected.").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let error = manager.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
                Button("Dismiss") { manager.errorMessage = nil }
            }
            Divider()
            LaunchAtLoginView(service: manager.launchAtLogin)
                .font(.callout)
            HStack {
                Button("Refresh") { manager.refresh() }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }.buttonStyle(.plain).foregroundStyle(.secondary).font(.callout)
        }
        .padding(18)
        .frame(width: 350)
        .background(MenuBarWindowReader(reference: menuBarWindow))
    }
}

struct AudioDeviceRow: View {
    let device: AudioDevice
    let onChange: (Double) -> Void
    @State private var level: Double = 0
    @State private var dragging = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "hifispeaker.fill").foregroundStyle(.secondary)
                Text(device.name).lineLimit(2)
                Spacer()
                if device.isMuted { Image(systemName: "speaker.slash.fill").help("Muted on the device") }
            }
            if device.volume != nil {
                HStack(spacing: 10) {
                    Slider(value: Binding(
                        get: { level },
                        set: { value in
                            level = value
                            onChange(value)
                        }
                    ), in: 0...1, onEditingChanged: { dragging = $0 })
                    .disabled(!device.canSetVolume)
                    .accessibilityLabel("\(device.name) volume")
                    Text(level.formatted(.percent.precision(.fractionLength(0))))
                        .monospacedDigit().font(.callout).frame(width: 44, alignment: .trailing)
                }
                if !device.canSetVolume {
                    Text("Volume is read-only").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Label("No software volume control", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .onAppear { level = device.volume ?? 0 }
        .onChange(of: device.volume) { _, value in
            if !dragging { level = value ?? 0 }
        }
    }
}
