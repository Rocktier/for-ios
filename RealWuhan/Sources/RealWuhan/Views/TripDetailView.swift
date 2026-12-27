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
    @State private var mapDayFilterId: String?
    @State private var selectedPlace: Place?
    @State private var taxiPlace: Place?
    @State private var editingNoteTarget: NoteTarget?
    @State private var noteDraft = ""
    @State private var removedItem: RemovedItem?
    @State private var lastOptimizedSnapshot: (dayId: String, previous: [TripItem])?
    @State private var toastTask: Task<Void, Never>?
    @StateObject private var placesVM = PlacesViewModel()
    @StateObject private var passport = PassportStore.shared

    private var trip: Trip? { viewModel.trip(by: tripId) }

    private struct NoteTarget: Identifiable {
        let dayId: String
        let item: TripItem
        var id: String { item.id }
    }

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
        .alert("Stop Note", isPresented: Binding(
            get: { editingNoteTarget != nil },
            set: { if !$0 { editingNoteTarget = nil } }
        )) {
            TextField("e.g. Go before 9am, bring passport", text: $noteDraft)
            Button("Cancel", role: .cancel) { editingNoteTarget = nil }
            Button("Save") {
                if let target = editingNoteTarget {
                    viewModel.updateItemNote(
                        tripId: tripId,
                        dayId: target.dayId,
                        itemId: target.item.id,
                        note: noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                    Haptic.success()
                }
                editingNoteTarget = nil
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
            } else if let optimized = lastOptimizedSnapshot {
                HStack(spacing: DesignSystem.Space.sm) {
                    Image(systemName: "wand.and.stars")
                        .font(.footnote)
                        .foregroundStyle(DesignSystem.accent)
                    Text("Reordered stops to reduce backtracking")
                        .font(DesignSystem.Typeface.footnote)
                        .foregroundStyle(DesignSystem.textPrimary)
                    Spacer(minLength: DesignSystem.Space.xs)
                    Button("Undo") {
                        viewModel.restoreDayOrder(tripId: tripId, dayId: optimized.dayId, items: optimized.previous)
                        lastOptimizedSnapshot = nil
                        Haptic.selection()
                    }
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.accent)
                    .frame(minWidth: 44, minHeight: 44)
                }
                .padding(.horizontal, DesignSystem.Space.md)
                .padding(.vertical, DesignSystem.Space.sm)
                .nothingCard()
                .padding(.horizontal, DesignSystem.Space.lg)
                .padding(.bottom, DesignSystem.Space.md)
                .transition(.move(edge: .bottom).combined(with: .opacity))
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
        let activeDays: [TripDay] = {
            if let filterId = mapDayFilterId, let match = trip.days.first(where: { $0.id == filterId }) {
                return [match]
            }
            return trip.days
        }()
        let places = activeDays
            .flatMap { $0.items.sorted(by: { $0.order < $1.order }) }
            .compactMap { item in placesVM.places.first { $0.id == item.placeId } }
        let coords = places.compactMap(\.coordinate).map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }
        if !trip.days.isEmpty {
            VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                if trip.days.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            dayMapChip(title: "All Days", selected: mapDayFilterId == nil) {
                                mapDayFilterId = nil
                            }
                            ForEach(Array(trip.days.enumerated()), id: \.element.id) { idx, day in
                                dayMapChip(title: "Day \(idx + 1)", selected: mapDayFilterId == day.id) {
                                    mapDayFilterId = day.id
                                }
                            }
                        }
                        .padding(.horizontal, DesignSystem.Space.lg)
                    }
                }
                if coords.count > 1 {
                    WuhanOfflineMapView(
                        places: places,
                        route: coords,
                        visitedPlaceIds: passport.visitedIds
                    ) { place in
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
        }
    }

    private func dayMapChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptic.selection()
            action()
        } label: {
            Text(title)
                .font(DesignSystem.Typeface.caption.weight(.semibold))
                .dsChip(selected: selected)
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    @ViewBuilder
    private func daySection(_ day: TripDay) -> some View {
        let orderedItems = day.items.sorted(by: { $0.order < $1.order })
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            HStack {
                Text(dayHeaderString(day.date))
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.textPrimary)
                Spacer()
                if orderedItems.count >= 3 {
                    Button {
                        if let previous = viewModel.optimizeDayOrder(
                            tripId: tripId,
                            dayId: day.id,
                            places: placesVM.places
                        ) {
                            Haptic.success()
                            lastOptimizedSnapshot = (day.id, previous)
                        }
                    } label: {
                        Label("Optimize", systemImage: "wand.and.stars")
                            .font(DesignSystem.Typeface.caption2.weight(.semibold))
                            .foregroundStyle(DesignSystem.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(DesignSystem.accentLight))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityIdentifier("trip.optimizeDay")
                }
                Text("\(day.items.count) place\(day.items.count == 1 ? "" : "s")")
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
            .padding(.horizontal, DesignSystem.Space.lg)

            if orderedItems.isEmpty {
                Text("No plans yet")
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, DesignSystem.Space.md)
            } else {
                VStack(spacing: DesignSystem.Space.xs) {
                    ForEach(Array(orderedItems.enumerated()), id: \.element.id) { index, item in
                        itemRow(item, index: index, total: orderedItems.count, dayId: day.id)
                        if index + 1 < orderedItems.count {
                            legConnector(from: item, to: orderedItems[index + 1])
                        }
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

    @ViewBuilder
    private func legConnector(from: TripItem, to: TripItem) -> some View {
        if let p1 = placesVM.places.first(where: { $0.id == from.placeId }),
           let p2 = placesVM.places.first(where: { $0.id == to.placeId }),
           let c1 = p1.coordinate, let c2 = p2.coordinate {
            let meters = OfflineBearing.straightLineMeters(
                from: CLLocationCoordinate2D(latitude: c1.latitude, longitude: c1.longitude),
                to: CLLocationCoordinate2D(latitude: c2.latitude, longitude: c2.longitude)
            )
            let walkMins = OfflineBearing.walkingMinutes(meters: meters)
            let crossRiver = OfflineBearing.crossesRiver(from: p1, to: p2)
            HStack(spacing: 6) {
                Rectangle()
                    .fill(DesignSystem.hairline)
                    .frame(width: 1.5, height: 18)
                    .padding(.leading, 18)
                Text("\(UnitFormatter.distance(meters: meters)) · ~\(walkMins) min walk")
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .monospacedDigit()
                if crossRiver {
                    Label("Cross River · Metro / Ferry", systemImage: "ferry.fill")
                        .font(DesignSystem.Typeface.caption2.weight(.semibold))
                        .foregroundStyle(DesignSystem.river)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(DesignSystem.riverSoft))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DesignSystem.Space.md)
            if crossRiver, let metro = p2.metro, !metro.isEmpty {
                Text("Next metro: \(metro)")
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .padding(.leading, 40)
            }
        }
    }

    private func itemRow(_ item: TripItem, index: Int, total: Int, dayId: String) -> some View {
        let place = placesVM.places.first { $0.id == item.placeId }
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 2) {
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
                    let stamped = passport.isVisited(place.id)
                    Button {
                        if stamped {
                            passport.removeVisited(place.id)
                            Haptic.selection()
                        } else {
                            passport.markVisited(place.id)
                            Haptic.success()
                        }
                    } label: {
                        Image(systemName: stamped ? "checkmark.seal.fill" : "seal")
                            .font(.subheadline)
                            .foregroundStyle(stamped ? DesignSystem.accent : DesignSystem.textTertiary)
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel(stamped ? "Remove passport stamp" : "Stamp in Wuhan Passport")

                    Button {
                        Haptic.selection()
                        taxiPlace = place
                    } label: {
                        Image(systemName: "car.fill")
                            .font(.subheadline)
                            .foregroundStyle(DesignSystem.accent)
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Taxi card for \(item.title)")
                    .accessibilityIdentifier("trip.itemTaxi")
                }

                Menu {
                    Button {
                        noteDraft = item.note
                        editingNoteTarget = NoteTarget(dayId: dayId, item: item)
                    } label: {
                        Label(item.note.isEmpty ? "Add Note" : "Edit Note", systemImage: "note.text")
                    }
                    if index > 0 {
                        Button {
                            viewModel.moveItem(tripId: tripId, dayId: dayId, itemId: item.id, delta: -1)
                        } label: {
                            Label("Move Up", systemImage: "arrow.up")
                        }
                    }
                    if index + 1 < total {
                        Button {
                            viewModel.moveItem(tripId: tripId, dayId: dayId, itemId: item.id, delta: 1)
                        } label: {
                            Label("Move Down", systemImage: "arrow.down")
                        }
                    }
                    Button(role: .destructive) {
                        removeItem(item, dayId: dayId)
                    } label: {
                        Label("Remove from Trip", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.body)
                        .foregroundStyle(DesignSystem.textTertiary)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("More actions for \(item.title)")
                .accessibilityIdentifier("trip.itemRemove")
            }

            if !item.note.isEmpty {
                Text(item.note)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textSecondary)
                    .padding(.leading, 32)
                    .padding(.bottom, 4)
            }
        }
        .padding(.horizontal, DesignSystem.Space.sm)
        .padding(.leading, DesignSystem.Space.xs)
        .padding(.vertical, 2)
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