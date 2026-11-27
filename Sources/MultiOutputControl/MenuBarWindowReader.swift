import AppKit
import SwiftUI

@MainActor
final class MenuBarWindowReference {
    weak var window: NSWindow?
}

/// Capture the popover's own window instead of relying on the app's key window.
struct MenuBarWindowReader: NSViewRepresentable {
    let reference: MenuBarWindowReference
    func makeNSView(context: Context) -> NSView {
        let view = MenuBarWindowHost(frame: .zero)
        view.reference = reference
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class MenuBarWindowHost: NSView {
    weak var reference: MenuBarWindowReference?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        reference?.window = window
    }
}
