// Created by Tyler Hillsman on 12/02/26.
import SwiftUI
import TransactionsCore

struct CountryPickerView: View {
    @Bindable var model: AppModel
    @State private var search = ""
    private var countries: [String] {
        (Locale.Region.isoRegions.map(\.identifier).filter { $0.count == 2 } + ["Unknown"])
            .filter { search.isEmpty || CountryRegion.countryName($0).localizedStandardContains(search) || $0.localizedStandardContains(search) }
            .sorted { CountryRegion.countryName($0).localizedStandardCompare(CountryRegion.countryName($1)) == .orderedAscending }
    }
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Countries").font(.headline)
                Spacer()
                Button("Clear") { model.filters.countries = [] }
            }.padding(.horizontal, 12).padding(.top, 12)
            TextField("Search countries", text: $search).textFieldStyle(.roundedBorder).padding(.horizontal, 12)
            List(countries, id: \.self) { code in
                Toggle("\(CountryRegion.flag(code)) \(CountryRegion.countryName(code))", isOn: Binding(
                    get: { model.filters.countries.contains(code) },
                    set: { if $0 { model.filters.countries.insert(code) } else { model.filters.countries.remove(code) } }
                )).toggleStyle(.checkbox)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .listRowSeparator(.hidden)
            }.listStyle(.plain)
        }.frame(width: 360, height: 440)
    }
}
