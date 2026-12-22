import SwiftUI
import MapKit

struct TripDetailView: View {
    @ObservedObject var viewModel: TripViewModel
    let tripId: String
    @Environment(\.dismiss) private var dismiss
    @State private var editingName = false
    @State private var editedName = ""
    @State private var showingAddPlace = false
    @State private var confirmingDelete = false
    @State private var selectedDayId: String?
    @StateObject private var placesVM = PlacesViewModel()

    private var trip: Trip? { viewModel.trip(by: tripId) }

    var body: some View {
        Group {
            if let trip = trip {
                content(for: trip)
            } else {
                VStack(spacing: DesignSystem.Space.sm) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle)
                        .foregroundStyle(DesignSystem.textTertiary)
                    Text("Trip not found")
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(trip?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    editedName = trip?.name ?? ""
                    editingName = true
                }
            }
            if let trip {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(
                        item: TripExporter.markdown(for: trip),
                        subject: Text(trip.name),
                        message: Text("Itinerary from RealWuhan")
                    ) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .tint(DesignSystem.accent)
                    .accessibilityLabel("Share itinerary")
                }
                // `swipeActions` on the Plan rows does nothing: those cards live in a
                // ScrollView, not a List, so the app shipped without any way to remove a trip.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        confirmingDelete = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityIdentifier("trip.delete")
                    .accessibilityLabel("Delete trip")
                }
            }
        }
        .confirmationDialog("Delete this trip?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Trip", role: .destructive) {
                viewModel.deleteTrip(tripId)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the itinerary and the places on it. It cannot be undone.")
        }
        .alert("Edit Trip Name", isPresented: $editingName) {
            TextField("Name", text: $editedName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                viewModel.updateTripName(tripId: tripId, name: editedName)
            }
        }
        .task { await placesVM.load() }
        .sheet(isPresented: $showingAddPlace) {
            if let dayId = selectedDayId {
                AddPlaceSheet(places: placesVM.places) { place in
                    viewModel.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: place.id, title: place.name)
                }
            }
        }
    }

    @ViewBuilder
    private func content(for trip: Trip) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Space.lg) {
                HStack {
                    Image(systemName: "calendar")
                        .foregroundStyle(DesignSystem.textTertiary)
                    Text(dateRangeString(trip.startDate, trip.endDate))
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textSecondary)
                    Spacer()
                    Text("\(trip.days.count) day\(trip.days.count == 1 ? "" : "s")")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textTertiary)
                }
                .padding(.horizontal, DesignSystem.Space.lg)
                .padding(.top, DesignSystem.Space.sm)

                tripRouteMap(for: trip)

                ForEach(trip.days) { day in
                    daySection(day)
                }
            }
            .padding(.bottom, DesignSystem.Space.xxl)
        }
        .modernListBackground()
    }

    @ViewBuilder
    private func tripRouteMap(for trip: Trip) -> some View {
        let places = trip.days
            .flatMap { $0.items.sorted(by: { $0.order < $1.order }) }
            .compactMap { item in placesVM.places.first { $0.id == item.placeId } }
        let coords = places.compactMap(\.coordinate).map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }
        if coords.count > 1 {
            WuhanOfflineMapView(places: places, route: coords) { _ in }
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(DesignSystem.hairline, lineWidth: 0.5)
                )
                .padding(.horizontal, DesignSystem.Space.lg)
                .accessibilityIdentifier("trip.routeMap")
        }
    }

    @ViewBuilder
    private func daySection(_ day: TripDay) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            HStack {
                Text(dayHeaderString(day.date))
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.textPrimary)
                Spacer()
                Text("\(day.items.count) place\(day.items.count == 1 ? "" : "s")")
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
            .padding(.horizontal, DesignSystem.Space.lg)

            if day.items.isEmpty {
                Text("No plans yet")
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, DesignSystem.Space.md)
            } else {
                VStack(spacing: DesignSystem.Space.xs) {
                    ForEach(day.items.sorted(by: { $0.order < $1.order })) { item in
                        itemRow(item, dayId: day.id)
                    }
                }
            }

            Button {
                selectedDayId = day.id
                showingAddPlace = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle")
                    Text("Add Place")
                }
                .font(DesignSystem.Typeface.subheadline)
                .foregroundStyle(DesignSystem.accent)
                .padding(.leading, DesignSystem.Space.lg)
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .padding(.vertical, DesignSystem.Space.sm)
    }

    private func itemRow(_ item: TripItem, dayId: String) -> some View {
        HStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: "mappin.circle.fill")
                .foregroundStyle(DesignSystem.accent)
                .font(.caption)
            Text(item.title)
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textPrimary)
            Spacer()
            Button {
                viewModel.removeItemFromDay(tripId: tripId, dayId: dayId, itemId: item.id)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .padding(.horizontal, DesignSystem.Space.lg)
        .padding(.vertical, 8)
    }

    private func dayHeaderString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: date)
    }

    private func dateRangeString(_ start: Date, _ end: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }
}