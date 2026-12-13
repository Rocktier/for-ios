import SwiftUI

struct PlanTabView: View {
    @StateObject private var viewModel = TripViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isEmpty {
                    emptyState
                } else {
                    tripList
                }
            }
            .navigationTitle("Plan")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.showingNewTrip = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .tint(DesignSystem.accent)
                }
            }
            .sheet(isPresented: $viewModel.showingNewTrip) {
                NewTripSheet { name, start, end in
                    viewModel.createTrip(name: name, startDate: start, endDate: end)
                }
            }
            .task { viewModel.loadTrips() }
        }
    }

    private var tripList: some View {
        ScrollView {
            VStack(spacing: DesignSystem.Space.md) {
                templatesSection

                ForEach(viewModel.trips) { trip in
                    NavigationLink(destination: TripDetailView(viewModel: viewModel, tripId: trip.id)) {
                        tripCard(trip)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, DesignSystem.Space.lg)
            .padding(.top, DesignSystem.Space.sm)
            .padding(.bottom, DesignSystem.Space.xxl + 56)
        }
        .modernListBackground()
    }

    private func tripCard(_ trip: Trip) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                Text(trip.name)
                    .font(DesignSystem.Typeface.headline)
                    .foregroundStyle(DesignSystem.textPrimary)
                Text("\(trip.days.count) day\(trip.days.count == 1 ? "" : "s")")
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textSecondary)
                Text(dateRangeString(trip.startDate, trip.endDate))
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(DesignSystem.textTertiary)
        }
        .padding(DesignSystem.Space.lg)
        .nothingCard()
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                viewModel.deleteTrip(trip.id)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: DesignSystem.Space.sm) {
                Image(systemName: "map")
                    .font(.largeTitle)
                    .foregroundStyle(DesignSystem.textTertiary)
                Text("No trips yet")
                    .font(DesignSystem.Typeface.headline)
                    .foregroundStyle(DesignSystem.textPrimary)
                Text("Create your first Wuhan itinerary!")
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)
                templatesSection
                    .padding(.top, DesignSystem.Space.lg)
                Button {
                    viewModel.showingNewTrip = true
                } label: {
                    Text("Create Trip")
                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(
                            Capsule()
                                .fill(DesignSystem.accent)
                        )
                        .foregroundStyle(DesignSystem.textOnAccent)
                }
                .buttonStyle(.plain)
                .padding(.top, DesignSystem.Space.sm)
            }
            .padding(.vertical, DesignSystem.Space.xl)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: - Templates

    @ViewBuilder
    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Start from a classic route")

            ForEach(TripTemplate.all) { template in
                Button {
                    viewModel.createTrip(from: template)
                } label: {
                    HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(template.name)
                                .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                                .foregroundStyle(DesignSystem.textPrimary)
                            Text(template.subtitle)
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("\(template.days.count) day\(template.days.count == 1 ? "" : "s")")
                                .font(DesignSystem.Typeface.caption2)
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.down.to.line")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DesignSystem.accent)
                            .padding(.top, 3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(DesignSystem.Space.md)
                    .nothingCard(cornerRadius: DesignSystem.Radius.md)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Creates this itinerary")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dateRangeString(_ start: Date, _ end: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }
}