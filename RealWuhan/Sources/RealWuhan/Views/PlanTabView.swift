import SwiftUI

struct PlanTabView: View {
    @StateObject private var viewModel = TripViewModel()
    @StateObject private var passport = PassportStore.shared
    @State private var pushedTripId: String?

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isEmpty {
                    emptyState
                } else {
                    tripList
                }
            }
            .navigationDestination(item: $pushedTripId) { id in
                TripDetailView(viewModel: viewModel, tripId: id)
            }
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
                passportLink

                templatesSection

                ForEach(viewModel.trips) { trip in
                    NavigationLink(destination: TripDetailView(viewModel: viewModel, tripId: trip.id)) {
                        tripCard(trip)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityIdentifier("tripCard")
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
                .buttonStyle(PressScaleButtonStyle())
                .padding(.top, DesignSystem.Space.sm)
                passportLink
                    .padding(.horizontal, DesignSystem.Space.lg)
                    .padding(.top, DesignSystem.Space.sm)
            }
            .padding(.vertical, DesignSystem.Space.xl)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: - Passport

    private var passportLink: some View {
        NavigationLink {
            WuhanPassportView()
        } label: {
            HStack(spacing: DesignSystem.Space.sm) {
                Image(systemName: "seal")
                    .font(.headline)
                    .foregroundStyle(DesignSystem.accent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(DesignSystem.accentLight))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wuhan Passport")
                        .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                        .foregroundStyle(DesignSystem.textPrimary)
                    Text(passport.count == 0
                         ? "Collect a stamp at every place you visit"
                         : "\(passport.count) stamp\(passport.count == 1 ? "" : "s") collected")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textTertiary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DesignSystem.textTertiary)
            }
            .padding(DesignSystem.Space.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nothingCard(cornerRadius: DesignSystem.Radius.md)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier("plan.passport")
        .accessibilityHint("Opens your Wuhan Passport stamps")
    }

    // MARK: - Templates

    @ViewBuilder
    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Start from a classic route")

            ForEach(TripTemplate.all) { template in
                Button {
                    let created = viewModel.createTrip(from: template)
                    Haptic.success()
                    pushedTripId = created.id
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
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("plan.template")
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