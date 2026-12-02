// Created by Tyler Hillsman on 12/02/26.
import SwiftUI

struct DateRangeView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var end: Date
    init(model: AppModel) {
        self.model = model
        _start = State(initialValue: model.filters.customStart)
        _end = State(initialValue: model.filters.customEnd)
    }
    var body: some View {
        NavigationStack {
            Form {
                DatePicker("From", selection: $start, displayedComponents: .date)
                DatePicker("Through", selection: $end, displayedComponents: .date)
                Text("Both dates are included, using this Mac's time zone.").font(.caption).foregroundStyle(.secondary)
                if Calendar.current.startOfDay(for: start) > Calendar.current.startOfDay(for: end) { Text("The end date must follow the start date.").foregroundStyle(.red) }
                Button("Apply Date Range") {
                    var filters = model.filters
                    filters.customStart = start; filters.customEnd = end; filters.date = .custom
                    model.filters = filters; dismiss()
                }.buttonStyle(.borderedProminent).disabled(Calendar.current.startOfDay(for: start) > Calendar.current.startOfDay(for: end))
            }.formStyle(.grouped)
            .navigationTitle("Date Range")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", role: .close) { dismiss() } } }
        }.frame(width: 390, height: 290)
    }
}
