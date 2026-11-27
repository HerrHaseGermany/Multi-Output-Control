import AppKit
import SwiftUI

/// Promote only the settings window, after SwiftUI attaches its content to it.
struct SettingsWindowActivationView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { SettingsWindowActivationHost() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class SettingsWindowActivationHost: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        // Defer until attachment finishes, avoiding activation during SwiftUI layout.
        Task { @MainActor [weak window] in
            guard let window else { return }
            NSApplication.shared.activate()
            window.makeKeyAndOrderFront(nil)
        }
    }
}
