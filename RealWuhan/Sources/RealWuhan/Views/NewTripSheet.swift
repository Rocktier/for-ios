import SwiftUI

struct NewTripSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var startDate = Date()
    @State private var endDate = Date().addingTimeInterval(86400 * 2)

    let onCreate: (String, Date, Date) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Trip Name") {
                    TextField("e.g. Wuhan 3-Day Adventure", text: $name)
                }
                Section("Dates") {
                    DatePicker("Start", selection: $startDate, displayedComponents: .date)
                    DatePicker("End", selection: $endDate, in: startDate..., displayedComponents: .date)
                }
                Section {
                    Text("\(dayCount) day\(dayCount == 1 ? "" : "s")")
                        .foregroundStyle(DesignSystem.textSecondary)
                }
            }
            .navigationTitle("New Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                        onCreate(name.trimmingCharacters(in: .whitespaces), startDate, endDate)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private var dayCount: Int {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate), to: calendar.startOfDay(for: endDate))
        return max(1, (components.day ?? 0) + 1)
    }
}