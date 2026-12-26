import SwiftUI

/// Pick a trip and a day for "Add to Trip" from a place detail. Kept as a
/// sheet instead of a menu so the day list stays readable when a trip has
/// more than a few days.
struct AddToTripSheet: View {
    let place: Place
    @ObservedObject var viewModel: TripViewModel
    /// Receives the trip name right before the sheet closes so the caller can
    /// show a confirmation the traveller actually sees after dismissal.
    var onAdded: ((String) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var showingNewTrip = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.trips.isEmpty {
                    ContentUnavailableView {
                        Label("No trip yet", systemImage: "calendar")
                    } description: {
                        Text("Create a trip or start from the 3-day template, then add places to its days.")
                    } actions: {
                        Button("Create Trip") {
                            showingNewTrip = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(DesignSystem.accent)
                        .accessibilityIdentifier("addTrip.createTrip")

                        Button("Use 3-Day Template") {
                            useThreeDayTemplate()
                        }
                        .buttonStyle(.bordered)
                        .tint(DesignSystem.accent)
                        .accessibilityIdentifier("addTrip.useTemplate")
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
                                        Haptic.success()
                                        onAdded?(trip.name)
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
        .sheet(isPresented: $showingNewTrip) {
            NewTripSheet { name, startDate, endDate in
                viewModel.createTrip(name: name, startDate: startDate, endDate: endDate)
                Haptic.success()
            }
        }
    }

    /// Empty-state shortcut the audit asked for: one tap gives a usable 3-day
    /// itinerary instead of sending the traveller off to find the Plan tab.
    private func useThreeDayTemplate() {
        guard let template = TripTemplate.all.first(where: { $0.id == "classic-3-days" })
            ?? TripTemplate.all.first else { return }
        viewModel.createTrip(from: template)
        Haptic.success()
    }

    private func dayLabel(for day: TripDay) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: day.date)
    }
}
