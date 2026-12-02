// Created by Tyler Hillsman on 12/02/26.
import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var loginEnabled = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    var body: some View {
        Form {
                Section("RevenueCat CLI") {
                    LabeledContent("Status", value: model.cliLocation == nil ? "Not installed" : model.cliAuthenticated ? "Connected" : "Installed · sign-in needed")
                    if let path = model.cliLocation { Text(path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
                    HStack {
                        if model.cliLocation == nil { Button("Install CLI") { Task { await model.installCLI() } } }
                        if model.cliLocation != nil { Button(model.cliAuthenticated ? "Reconnect CLI…" : "Sign In…") { Task { await model.loginCLI() } } }
                        Button("Choose CLI…") { chooseCLI() }
                    }.disabled(model.cliBusy || model.isDemo)
                    if model.cliBusy { ProgressView().controlSize(.small) }
                    if let message = model.setupMessage { Text(message).font(.caption).foregroundStyle(.secondary) }
                }
                Section("Transaction Feed") {
                    LabeledContent("Dashboard", value: model.hasSession ? "Connected" : "Not connected")
                    Text("A separate dashboard sign-in supplies the recent transaction feed. Its session stays in this Mac's Keychain.").font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button(model.hasSession ? "Reconnect Dashboard…" : "Connect Dashboard…") { model.openDashboardSignIn() }.disabled(model.isDemo)
                        if model.hasSession { Button("Disconnect", role: .destructive) { model.disconnectDashboard() }.disabled(model.isDemo) }
                    }
                }
                Section("General") {
                    Toggle("Show in Menu Bar", isOn: $model.showMenuBarIcon)
                    Toggle("Launch at Login", isOn: $loginEnabled)
                        .disabled(model.isDemo)
                        .onChange(of: loginEnabled) { _, value in
                            do {
                                if value { try SMAppService.mainApp.register() }
                                else { try SMAppService.mainApp.unregister() }
                                if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                                loginError = nil
                            } catch { loginError = error.localizedDescription }
                        }
                    if let loginError { Text(loginError).font(.caption).foregroundStyle(.red) }
                    Text("Refreshes every 30 seconds while the app runs, including with the popover and window closed. Pauses during sleep and while offline.").font(.caption).foregroundStyle(.secondary)
                }
                Section {
                    Text("App version means the customer's last-seen version. Transaction data uses RevenueCat's private dashboard API, which may change.").font(.caption).foregroundStyle(.secondary)
                    Link("Documentation & Releases", destination: URL(string: "https://github.com/thillsman/Transactions")!)
                    Text("Transactions \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Development") · MIT · Tyler Hillsman").font(.caption2).foregroundStyle(.secondary)
                }
        }.formStyle(.grouped).frame(width: 480, height: 600)
    }
    private func chooseCLI() {
        let panel = NSOpenPanel()
        panel.title = "Choose the RevenueCat CLI (rc)"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            model.cliPath = url.path
            Task { await model.checkCLI() }
        }
    }
}
