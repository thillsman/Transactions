// Created by Tyler Hillsman on 12/02/26.
import SwiftUI

struct PriceRangeView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var minimum: String
    @State private var maximum: String
    init(model: AppModel) {
        self.model = model
        _minimum = State(initialValue: model.filters.minimumPrice)
        _maximum = State(initialValue: model.filters.maximumPrice)
    }
    private var valid: Bool {
        let minValue = Decimal(string: minimum), maxValue = Decimal(string: maximum)
        return (minimum.isEmpty || (minValue != nil && minValue! >= 0)) &&
            (maximum.isEmpty || (maxValue != nil && maxValue! >= 0)) &&
            (minValue == nil || maxValue == nil || minValue! <= maxValue!)
    }
    var body: some View {
        NavigationStack {
            Form {
                TextField("Minimum (USD)", text: $minimum, prompt: Text("No minimum"))
                TextField("Maximum (USD)", text: $maximum, prompt: Text("No maximum"))
                Text("Use a decimal point. Bounds are inclusive; leave either blank for no limit.").font(.caption).foregroundStyle(.secondary)
                if !valid { Text("Enter a valid price range.").foregroundStyle(.red) }
                Button("Apply Price Range") {
                    var filters = model.filters
                    filters.minimumPrice = minimum; filters.maximumPrice = maximum; filters.price = .custom
                    model.filters = filters; dismiss()
                }.buttonStyle(.borderedProminent).disabled(!valid)
            }.formStyle(.grouped)
            .navigationTitle("Price Range")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", role: .close) { dismiss() } } }
        }.frame(width: 390, height: 290)
    }
}
