import SwiftUI
import MapKit

struct TripDetailView: View {
    @ObservedObject var viewModel: TripViewModel
    let tripId: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editingName = false
    @State private var editedName = ""
    @State private var showingAddPlace = false
    @State private var confirmingDelete = false
    @State private var selectedDayId: String?
    @State private var selectedPlace: Place?
    @State private var taxiPlace: Place?
    @State private var removedItem: RemovedItem?
    @State private var toastTask: Task<Void, Never>?
    @StateObject private var placesVM = PlacesViewModel()

    private var trip: Trip? { viewModel.trip(by: tripId) }

    private struct RemovedItem: Identifiable, Equatable {
        let item: TripItem
        let dayId: String
        var id: String { item.id }
    }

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
        .navigationDestination(item: $selectedPlace) { place in
            PlaceDetailView(place: place)
        }
        .fullScreenCover(item: $taxiPlace) { place in
            TaxiCardView(place: place)
        }
        .overlay(alignment: .bottom) {
            if let removed = removedItem {
                undoToast(removed)
            }
        }
    }

    @ViewBuilder
    private func undoToast(_ removed: RemovedItem) -> some View {
        HStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: "trash")
                .font(.footnote)
                .foregroundStyle(DesignSystem.textTertiary)
            Text("Removed \(removed.item.title)")
                .font(DesignSystem.Typeface.footnote)
                .foregroundStyle(DesignSystem.textPrimary)
                .lineLimit(2)
            Spacer(minLength: DesignSystem.Space.xs)
            Button("Undo") {
                toastTask?.cancel()
                viewModel.restoreItem(tripId: tripId, dayId: removed.dayId, item: removed.item)
                Haptic.success()
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { removedItem = nil }
            }
            .font(DesignSystem.Typeface.subheadline.weight(.semibold))
            .foregroundStyle(DesignSystem.accent)
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityIdentifier("trip.undoRemove")
        }
        .padding(.horizontal, DesignSystem.Space.md)
        .padding(.vertical, DesignSystem.Space.sm)
        .nothingCard()
        .padding(.horizontal, DesignSystem.Space.lg)
        .padding(.bottom, DesignSystem.Space.md)
        .transition(.move(edge: .bottom).combined(with: .opacity))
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
            WuhanOfflineMapView(places: places, route: coords) { place in
                selectedPlace = place
            }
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
        let place = placesVM.places.first { $0.id == item.placeId }
        return HStack(spacing: DesignSystem.Space.xs) {
            if let place {
                Button {
                    selectedPlace = place
                } label: {
                    itemRowLabel(item, showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trip.item")
                .accessibilityHint("Opens place details")
            } else {
                itemRowLabel(item, showsChevron: false)
            }

            if let place {
                Button {
                    Haptic.selection()
                    taxiPlace = place
                } label: {
                    Image(systemName: "car.fill")
                        .font(.body)
                        .foregroundStyle(DesignSystem.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Taxi card for \(item.title)")
                .accessibilityIdentifier("trip.itemTaxi")
            }

            Button {
                removeItem(item, dayId: dayId)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Remove \(item.title) from trip")
            .accessibilityIdentifier("trip.itemRemove")
        }
        .padding(.horizontal, DesignSystem.Space.sm)
        .padding(.leading, DesignSystem.Space.xs)
        .padding(.vertical, 4)
    }

    private func itemRowLabel(_ item: TripItem, showsChevron: Bool) -> some View {
        HStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: "mappin.circle.fill")
                .foregroundStyle(DesignSystem.accent)
                .font(.caption)
            Text(item.title)
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textPrimary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(DesignSystem.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func removeItem(_ item: TripItem, dayId: String) {
        let removed = RemovedItem(item: item, dayId: dayId)
        viewModel.removeItemFromDay(tripId: tripId, dayId: dayId, itemId: item.id)
        Haptic.selection()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            removedItem = removed
        }
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            guard removedItem?.id == removed.id else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                removedItem = nil
            }
        }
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