// Created by Tyler Hillsman on 12/02/26.
import SwiftUI

struct WelcomeView: View {
    @Bindable var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer(minLength: 0)
            Image(systemName: "arrow.left.arrow.right.circle.fill").font(.largeTitle).foregroundStyle(.indigo)
            VStack(alignment: .leading, spacing: 8) {
                Text("Your transactions, a click away.").font(.title2.weight(.semibold))
                Text("Connect RevenueCat once. Transactions keeps your feed up to date in the menu bar, even with this window closed.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: model.cliLocation == nil ? "terminal" : "checkmark.circle.fill").foregroundStyle(model.cliLocation == nil ? Color.secondary : Color.green)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("RevenueCat CLI").font(.headline)
                        if let path = model.cliLocation { Text(path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
                        else {
                            Text("Install the official CLI without Homebrew or a Terminal.").font(.caption).foregroundStyle(.secondary)
                            Button("Install RevenueCat CLI") { Task { await model.installCLI() } }.disabled(model.cliBusy)
                        }
                    }
                }
                if model.cliLocation != nil && !model.cliAuthenticated {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "person.crop.circle").foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Connect the CLI").font(.headline)
                            Button("Sign In with RevenueCat") { Task { await model.loginCLI() } }.disabled(model.cliBusy)
                        }
                    }
                }
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "arrow.left.arrow.right").foregroundStyle(.indigo)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Connect your transaction feed").font(.headline)
                        Text("The feed uses a separate dashboard session because the official CLI doesn't expose recent transactions.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Button("Connect Dashboard…") { model.openDashboardSignIn() }.buttonStyle(.borderedProminent)
                    }
                }
            }
            if model.cliBusy { ProgressView().controlSize(.small) }
            if let message = model.setupMessage { Text(message).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
            if let message = model.errorMessage { Text(message).font(.caption).foregroundStyle(.orange) }
            Spacer(minLength: 0)
            Button("Choose an Existing CLI…") { model.openSettings() }.buttonStyle(.link)
        }.padding(28).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
