// Created by Tyler Hillsman on 12/02/26.
import SwiftUI
import TransactionsCore

struct CountryPickerView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    private var countries: [String] {
        (Locale.Region.isoRegions.map(\.identifier).filter { $0.count == 2 } + ["Unknown"])
            .filter { search.isEmpty || CountryRegion.countryName($0).localizedStandardContains(search) || $0.localizedStandardContains(search) }
            .sorted { CountryRegion.countryName($0).localizedStandardCompare(CountryRegion.countryName($1)) == .orderedAscending }
    }
    var body: some View {
        NavigationStack {
            List(countries, id: \.self) { code in
                Button {
                    if model.filters.countries.contains(code) { model.filters.countries.remove(code) }
                    else { model.filters.countries.insert(code) }
                } label: {
                    HStack {
                        Text("\(CountryRegion.flag(code)) \(CountryRegion.countryName(code))")
                        Spacer()
                        if model.filters.countries.contains(code) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }.contentShape(.rect)
                }.buttonStyle(.plain)
            }
            .searchable(text: $search, prompt: "Search countries")
            .navigationTitle("Countries")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", role: .close) { dismiss() } }
                ToolbarItem { Button("Clear") { model.filters.countries = [] } }
            }
        }.frame(width: 400, height: 480)
    }
}
