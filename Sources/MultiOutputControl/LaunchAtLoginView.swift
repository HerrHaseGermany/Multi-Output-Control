import SwiftUI
import ServiceManagement

struct LaunchAtLoginView: View {
    @ObservedObject var service: LaunchAtLoginService
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Launch at login", isOn: Binding(
                get: { service.isSelected },
                set: { service.setEnabled($0) }
            ))
            .toggleStyle(.checkbox)
            if service.status == .requiresApproval {
                Text("Allow this app in System Settings → General → Login Items.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Open Login Items…") { service.openLoginItems() }.font(.caption)
            }
            if let message = service.errorMessage {
                Text(message).font(.caption).foregroundStyle(.red)
            }
        }
        .onAppear { service.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            service.refresh()
        }
    }
}
