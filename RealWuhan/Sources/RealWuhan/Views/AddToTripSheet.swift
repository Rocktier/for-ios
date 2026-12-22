import SwiftUI

/// Pick a trip and a day for "Add to Trip" from a place detail. Kept as a
/// sheet instead of a menu so the day list stays readable when a trip has
/// more than a few days.
struct AddToTripSheet: View {
    let place: Place
    @ObservedObject var viewModel: TripViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.trips.isEmpty {
                    ContentUnavailableView {
                        Label("No trip yet", systemImage: "calendar")
                    } description: {
                        Text("Create a trip in the Plan tab first, then add places to its days.")
                    }
                } else {
                    List {
                        ForEach(viewModel.trips) { trip in
                            Section(trip.name) {
                                ForEach(trip.days) { day in
                                    Button {
                                        viewModel.addPlaceToDay(
                                            tripId: trip.id,
                                            dayId: day.id,
                                            placeId: place.id,
                                            title: place.name
                                        )
                                        dismiss()
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(dayLabel(for: day))
                                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                                    .foregroundStyle(DesignSystem.textPrimary)
                                                Text("\(day.items.count) place\(day.items.count == 1 ? "" : "s")")
                                                    .font(DesignSystem.Typeface.caption)
                                                    .foregroundStyle(DesignSystem.textTertiary)
                                                    .accessibilityIdentifier("addTrip.dayCount")
                                            }
                                            Spacer()
                                            Image(systemName: "plus.circle")
                                                .foregroundStyle(DesignSystem.accent)
                                        }
                                        // A plain button in a List only hit-tests its drawn
                                        // content; without this the gap between the label and
                                        // the icon swallows taps across the middle of the row.
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PressScaleButtonStyle())
                                    .accessibilityIdentifier("addTrip.day")
                                }
                            }
                        }
                    }
                    #if os(iOS)
                    .listStyle(.insetGrouped)
                    #endif
                }
            }
            .navigationTitle("Add to Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .modernListBackground()
    }

    private func dayLabel(for day: TripDay) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: day.date)
    }
}
