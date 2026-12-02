// Created by Tyler Hillsman on 12/02/26.
import SwiftUI

struct VersionPickerView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    private var versions: [String] {
        Array(Set(model.availableVersions + ["Unknown"])).filter { search.isEmpty || $0.localizedStandardContains(search) }
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
    }
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 8) {
                Text("Customer's last-seen app version").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12)
                if model.availableMobileApps.count > 1 {
                    Picker("Last-seen app", selection: $model.filters.mobileAppID) {
                        Text("Any app").tag("")
                        ForEach(model.availableMobileApps, id: \.id) { app in Text(app.name ?? app.id).tag(app.id) }
                    }.padding(.horizontal, 12)
                }
                List(versions, id: \.self) { version in
                    Button {
                        if model.filters.versions.contains(version) { model.filters.versions.remove(version) }
                        else { model.filters.versions.insert(version) }
                    } label: {
                        HStack {
                            Text(version)
                            Spacer()
                            if model.filters.versions.contains(version) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }.contentShape(.rect)
                    }.buttonStyle(.plain)
                }.listStyle(.plain)
                HStack {
                    if model.checkingVersions { ProgressView().controlSize(.mini) }
                    Text(model.checkingVersions ? "Checking \(model.unresolvedVersions) customers…" : "Choices grow as older transactions load.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                }.padding(.horizontal, 12).padding(.bottom, 10)
            }
            .searchable(text: $search, prompt: "Find a version")
            .navigationTitle("App Version")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", role: .close) { dismiss() } }
                ToolbarItem { Button("Clear") { model.filters.versions = []; model.filters.mobileAppID = "" } }
            }
        }.onAppear { model.requestVersions() }
    }
}
