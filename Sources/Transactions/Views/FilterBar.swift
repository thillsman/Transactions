// Created by Tyler Hillsman on 12/02/26.
import SwiftUI
import TransactionsCore

struct FilterBar: View {
    @Bindable var model: AppModel
    @State private var showingVersions = false
    @FocusState private var searching: Bool
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Menu {
                    Button("All projects") { selectProject("") }
                    ForEach(model.projects) { project in
                        Button { selectProject(project.dashboardID) } label: {
                            Label(project.name, systemImage: model.filters.projectID == project.dashboardID ? "checkmark" : "app")
                        }
                    }
                } label: {
                    Label(selectedProjectName, systemImage: "square.grid.2x2")
                }
                .menuStyle(.borderlessButton).fixedSize()
                Spacer()
                Picker("Environment", selection: $model.filters.sandbox) {
                    Text("Production").tag(false)
                    Text("Sandbox").tag(true)
                }.pickerStyle(.segmented).frame(width: 185).labelsHidden()
            }.padding(.horizontal, 16)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { statusMenu; dateMenu; countryMenu; storeMenu; priceMenu; versionButton }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) { statusMenu; dateMenu; countryMenu }
                    HStack(spacing: 8) { storeMenu; priceMenu; versionButton }
                }
            }
            .buttonStyle(.bordered).controlSize(.regular)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            if !model.inWindow {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search product, customer, or transaction", text: $model.filters.search)
                    .textFieldStyle(.plain).focused($searching)
                if !model.filters.search.isEmpty {
                    Button("Clear Search", systemImage: "xmark.circle.fill") { model.filters.search = "" }
                        .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                }
            }
            .padding(8).background(Color(nsColor: .controlBackgroundColor), in: .rect(cornerRadius: 5))
            .padding(.horizontal, 16)
            .background {
                Button("Find") { searching = true }.keyboardShortcut("f").hidden()
            }
            }
        }
        .padding(.vertical, 12)
    }
    private var versionButton: some View {
        Button { model.prepareForExtendedInteraction(); showingVersions = true } label: {
            Text(model.filters.versions.isEmpty ? "Version…" : "Version (\(model.filters.versions.count))…")
        }
        .popover(isPresented: $showingVersions) { VersionPickerView(model: model).frame(width: 340, height: 420) }
    }
    private var selectedProjectName: String {
        model.projects.first { $0.dashboardID == model.filters.projectID }?.name ?? "All projects"
    }
    private var statusMenu: some View {
        Menu {
            selectionButton("Paid Only", selected: model.filters.paidOnly) { model.filters.paidOnly.toggle() }
            selectionButton("No Family Shared", selected: model.filters.excludeFamily) { model.filters.excludeFamily.toggle() }
            selectionButton("Trials & Conversions", selected: model.filters.statuses == [.trial, .conversion]) {
                model.filters.statuses = model.filters.statuses == [.trial, .conversion] ? [] : [.trial, .conversion]
            }
            Divider()
            ForEach(TransactionStatus.allCases) { status in
                selectionButton(status.rawValue, selected: model.filters.statuses.contains(status)) { toggle(status, in: &model.filters.statuses) }
            }
            Divider()
            Button("Any status") { model.filters.statuses = []; model.filters.paidOnly = false; model.filters.excludeFamily = false }
        } label: { Text(statusTitle) }
        .menuStyle(.borderedButton).fixedSize()
    }
    private var statusTitle: String {
        let count = model.filters.statuses.count + (model.filters.paidOnly ? 1 : 0) + (model.filters.excludeFamily ? 1 : 0)
        return count == 0 ? "Status" : "Status (\(count))"
    }
    private var dateMenu: some View {
        Menu {
            ForEach(DatePreset.allCases) { preset in
                Button {
                    if preset == .custom { model.prepareForExtendedInteraction(); model.showingDateRange = true }
                    else { model.filters.date = preset }
                } label: {
                    Label(preset.rawValue, systemImage: model.filters.date == preset ? "checkmark" : "calendar")
                }
            }
        } label: { Text(model.filters.date == .custom ? "Custom dates" : model.filters.date.rawValue) }
        .menuStyle(.borderedButton).fixedSize()
    }
    private var countryMenu: some View {
        Menu {
            ForEach(CountryRegion.allCases) { region in
                selectionButton(region.rawValue, selected: region.codes.isSubset(of: model.filters.countries)) {
                    if region.codes.isSubset(of: model.filters.countries) { model.filters.countries.subtract(region.codes) }
                    else { model.filters.countries.formUnion(region.codes) }
                }
            }
            Divider()
            Button("Countries…", systemImage: "globe") { model.prepareForExtendedInteraction(); model.showingCountries = true }
            Button("Any country") { model.filters.countries = [] }
        } label: { Text(model.filters.countries.isEmpty ? "Country" : "Country (\(model.filters.countries.count))") }
        .menuStyle(.borderedButton).fixedSize()
        .popover(isPresented: $model.showingCountries) { CountryPickerView(model: model) }
    }
    private var storeMenu: some View {
        Menu {
            ForEach(TransactionFilters.storeNames, id: \.self) { name in
                selectionButton(name, selected: model.filters.stores.contains(name)) { toggle(name, in: &model.filters.stores) }
            }
            Divider()
            Button("Any store") { model.filters.stores = [] }
        } label: { Text(model.filters.stores.isEmpty ? "Store" : "Store (\(model.filters.stores.count))") }
        .menuStyle(.borderedButton).fixedSize()
    }
    private var priceMenu: some View {
        Menu {
            ForEach(PricePreset.allCases) { preset in
                Button {
                    if preset == .custom { model.prepareForExtendedInteraction(); model.showingPriceRange = true }
                    else { model.filters.price = preset }
                } label: { Label(preset.rawValue, systemImage: model.filters.price == preset ? "checkmark" : "dollarsign") }
            }
        } label: { Text(model.filters.price == .all ? "Price" : model.filters.price == .custom ? "Custom price" : model.filters.price.rawValue) }
        .menuStyle(.borderedButton).fixedSize()
    }
    private func selectionButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: selected ? "checkmark" : "circle") }
    }
    private func toggle<T: Hashable>(_ item: T, in set: inout Set<T>) {
        if set.contains(item) { set.remove(item) } else { set.insert(item) }
    }
    private func selectProject(_ id: String) {
        var filters = model.filters
        filters.projectID = id; filters.mobileAppID = ""; filters.versions = []
        model.filters = filters
    }
}
