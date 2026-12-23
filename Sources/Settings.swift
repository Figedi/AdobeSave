import AppKit
import SwiftUI

final class SettingsModel: ObservableObject {
    struct App: Identifiable {
        let id: String
        let name: String
        let watched: Bool
    }

    @Published var apps: [App] = []
    @Published var automaticUpdates = false
    @Published var startsAtLogin = false
    @Published var loginNeedsApproval = false
    @Published var loginError: String?
    @Published var automation = false
    @Published var accessibilityEnabled = false

    var refresh: () -> Void = {}
    var setWatched: (String, Bool) -> Void = { _, _ in }
    var toggleUpdates: () -> Void = {}
    var toggleLogin: () -> Void = {}
    var toggleAutomation: () -> Void = {}
    var openAccessibility: () -> Void = {}
}

final class SettingsWindowController: NSWindowController {
    init(model: SettingsModel) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 540),
                              styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "AdobeSave Settings"
        window.contentViewController = NSHostingController(rootView: SettingsView(model: model))
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) { nil }
}

private struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        Form {
            Section {
                if model.apps.isEmpty {
                    Text("No Adobe apps found")
                        .foregroundStyle(.secondary)
                }
                ForEach(model.apps) { app in
                    Toggle(app.name, isOn: Binding(get: { app.watched }, set: { model.setWatched(app.id, $0) }))
                }
            } header: {
                Text("Watch Adobe apps")
            } footer: {
                Text("Reminders appear after 10, 20, 30 and 60 minutes without saving.")
            }

            Section("General") {
                Toggle("Start AdobeSave at login", isOn: Binding(get: { model.startsAtLogin }, set: { _ in model.toggleLogin() }))
                if model.loginNeedsApproval {
                    Button("Approve in Login Items…", action: model.toggleLogin)
                }
                if let error = model.loginError {
                    Text(error).font(.callout).foregroundStyle(.red).textSelection(.enabled)
                }
                Toggle("Automatically check for updates", isOn: Binding(get: { model.automaticUpdates }, set: { _ in model.toggleUpdates() }))
            }

            Section {
                Toggle("Check all tabs via Automation", isOn: Binding(get: { model.automation }, set: { _ in model.toggleAutomation() }))
            } header: {
                Text("Document detection")
            } footer: {
                Text("Checks documents in Acrobat, Photoshop, Illustrator and InDesign. macOS may ask you to allow access to each app.")
            }

            Section {
                HStack {
                    Label(model.accessibilityEnabled ? "Accessibility enabled" : "Accessibility access needed",
                          systemImage: model.accessibilityEnabled ? "checkmark.circle.fill" : "hand.raised")
                    Spacer()
                    if !model.accessibilityEnabled {
                        Button("Enable…", action: model.openAccessibility)
                    }
                }
            } header: {
                Text("Permissions")
            } footer: {
                Text("Allows AdobeSave to detect edited windows and the ⌘S shortcut.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 540)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refresh() }
    }
}
