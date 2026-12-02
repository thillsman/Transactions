// Created by Tyler Hillsman on 12/02/26.
import SwiftUI

struct VersionPickerView: View {
    @Bindable var model: AppModel
    @State private var search = ""
    private var versions: [String] {
        Array(Set(model.availableVersions + ["Unknown"])).filter { search.isEmpty || $0.localizedStandardContains(search) }
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("App Version").font(.headline)
                Spacer()
                Button("Clear") { model.filters.versions = []; model.filters.mobileAppID = "" }
            }.padding(.horizontal, 12).padding(.top, 12)
            Text("Customer's last-seen app version").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12)
            TextField("Find a version", text: $search).textFieldStyle(.roundedBorder).padding(.horizontal, 12)
            if model.availableMobileApps.count > 1 {
                Picker("Last-seen app", selection: $model.filters.mobileAppID) {
                    Text("Any app").tag("")
                    ForEach(model.availableMobileApps, id: \.id) { app in Text(app.name ?? app.id).tag(app.id) }
                }.padding(.horizontal, 12)
            }
            List(versions, id: \.self) { version in
                Toggle(version, isOn: Binding(
                    get: { model.filters.versions.contains(version) },
                    set: { if $0 { model.filters.versions.insert(version) } else { model.filters.versions.remove(version) } }
                )).toggleStyle(.checkbox)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .listRowSeparator(.hidden)
            }.listStyle(.plain)
            HStack {
                if model.checkingVersions { ProgressView().controlSize(.mini) }
                Text(model.checkingVersions ? "Checking \(model.unresolvedVersions) customers…" : "Choices grow as older transactions load.")
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer()
            }.padding(.horizontal, 12).padding(.bottom, 10)
        }.onAppear { model.requestVersions() }
    }
}
