import AppKit
import SwiftUI

/// A public-API overlay. Never activates the app or takes keyboard/mouse focus.
@MainActor
final class VolumeHUDController {
    private let state = VolumeHUDState()
    private var panel: VolumeHUDPanel?
    private var dismissTask: Task<Void, Never>?

    func show(volume: Double) {
        guard volume.isFinite else { return }
        dismissTask?.cancel()
        state.volume = min(1, max(0, volume))
        let panel = panel ?? makePanel()
        self.panel = panel
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(
            x: visible.midX - panel.frame.width / 2,
            y: visible.maxY - panel.frame.height - 24
        ))
        // Replace an in-flight fade if a new press arrives during dismissal.
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        panel.animator().alphaValue = 1
        NSAnimationContext.endGrouping()
        panel.orderFrontRegardless()
        dismissTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(1250))
                guard let self, !Task.isCancelled else { return }
                await NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.18
                    panel.animator().alphaValue = 0
                }
                guard !Task.isCancelled else { return }
                panel.orderOut(nil)
                self.dismissTask = nil
            } catch { /* Another key press restarts the display interval. */ }
        }
    }

    private func makePanel() -> VolumeHUDPanel {
        let size = NSSize(width: 216, height: 124)
        let panel = VolumeHUDPanel(contentRect: NSRect(origin: .zero, size: size),
                                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.isExcludedFromWindowsMenu = true
        panel.isRestorable = false
        panel.title = "Volume"
        let material = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        material.material = .hudWindow
        material.blendingMode = .behindWindow
        material.state = .active
        material.wantsLayer = true
        material.layer?.cornerRadius = 22
        material.layer?.masksToBounds = true
        let content = NSHostingView(rootView: VolumeHUDView(state: state))
        content.frame = material.bounds
        content.autoresizingMask = [.width, .height]
        material.addSubview(content)
        panel.contentView = material
        return panel
    }
}

private final class VolumeHUDPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
private final class VolumeHUDState: ObservableObject {
    @Published var volume = 0.0
}

private struct VolumeHUDView: View {
    @ObservedObject var state: VolumeHUDState
    private var symbol: String {
        if state.volume == 0 { return "speaker.slash.fill" }
        if state.volume < 0.34 { return "speaker.wave.1.fill" }
        if state.volume < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }
    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 32, weight: .medium))
                    .frame(width: 48)
                Text(state.volume.formatted(.percent.precision(.fractionLength(0))))
                    .font(.system(size: 24, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .frame(width: 70, alignment: .trailing)
            }
            HStack(spacing: 3) {
                ForEach(0..<16) { index in
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(.primary.opacity(Double(index) < state.volume * 16 ? 0.9 : 0.15))
                        .frame(height: 7)
                }
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 24)
        .frame(width: 216, height: 124)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.volume == 0 ? "Muted" : "Volume \(state.volume.formatted(.percent.precision(.fractionLength(0))))")
    }
}
