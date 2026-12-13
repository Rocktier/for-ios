import SwiftUI

struct WeatherGuideView: View {
    @StateObject private var viewModel = WeatherGuideViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Weather Guide")

            if viewModel.isLoading {
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading weather guide…")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.vertical, DesignSystem.Space.sm)
            } else if let error = viewModel.errorMessage {
                Text(error)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.warmRed)
                    .padding(.vertical, DesignSystem.Space.sm)
            } else {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    ForEach(viewModel.seasons) { season in
                        NavigationLink {
                            seasonDetail(season)
                        } label: {
                            HStack {
                                Image(systemName: season.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(seasonIconColor(season.id))
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(season.name)
                                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                        .foregroundStyle(DesignSystem.textPrimary)
                                    Text(season.months)
                                        .font(DesignSystem.Typeface.caption2)
                                        .foregroundStyle(DesignSystem.textTertiary)
                                }
                                Spacer()
                                Text(UnitFormatter.temperatureRange(season.temperatureRange))
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.textSecondary)
                                    .multilineTextAlignment(.trailing)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }

                    if !viewModel.generalTips.isEmpty {
                        Divider()
                            .padding(.vertical, DesignSystem.Space.xs)

                        Text("General Tips")
                            .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                            .foregroundStyle(DesignSystem.textPrimary)
                            .padding(.top, DesignSystem.Space.xs)

                        ForEach(Array(viewModel.generalTips.enumerated()), id: \.offset) { index, tip in
                            HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(DesignSystem.warmGreen)
                                    .frame(width: 16)
                                Text(tip)
                                    .font(DesignSystem.Typeface.subheadline)
                                    .foregroundStyle(DesignSystem.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
        .task { viewModel.load() }
    }

    @ViewBuilder
    private func seasonDetail(_ season: SeasonInfo) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                    HStack {
                        Image(systemName: season.icon)
                            .font(.title)
                            .foregroundStyle(seasonIconColor(season.id))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(season.name)
                                .font(DesignSystem.Typeface.title3.weight(.bold))
                            Text(season.months)
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                        Spacer()
                        Text(UnitFormatter.temperatureRange(season.temperatureRange))
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textSecondary)
                    }

                    Text(season.description)
                        .font(DesignSystem.Typeface.body)
                        .foregroundStyle(DesignSystem.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section("Clothing Advice") {
                Text(season.clothingAdvice)
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !season.pros.isEmpty {
                Section("Pros") {
                    ForEach(season.pros, id: \.self) { pro in
                        HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                            Image(systemName: "hand.thumbsup.fill")
                                .font(.caption)
                                .foregroundStyle(DesignSystem.warmGreen)
                            Text(pro)
                                .font(DesignSystem.Typeface.body)
                                .foregroundStyle(DesignSystem.textSecondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            if !season.cons.isEmpty {
                Section("Cons") {
                    ForEach(season.cons, id: \.self) { con in
                        HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                            Image(systemName: "hand.thumbsdown.fill")
                                .font(.caption)
                                .foregroundStyle(DesignSystem.warmRed)
                            Text(con)
                                .font(DesignSystem.Typeface.body)
                                .foregroundStyle(DesignSystem.textSecondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            if !season.tips.isEmpty {
                Section("Tips") {
                    ForEach(season.tips, id: \.self) { tip in
                        HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption)
                                .foregroundStyle(DesignSystem.warmAmber)
                            Text(tip)
                                .font(DesignSystem.Typeface.body)
                                .foregroundStyle(DesignSystem.textSecondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            if let events = season.specialEvents, !events.isEmpty {
                Section("Events & Festivals") {
                    ForEach(events, id: \.self) { event in
                        HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                            Image(systemName: "sparkles")
                                .font(.caption)
                                .foregroundStyle(DesignSystem.accent)
                            Text(event)
                                .font(DesignSystem.Typeface.body)
                                .foregroundStyle(DesignSystem.textSecondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .modernListBackground()
        .navigationTitle(season.name)
    }

    private func seasonIconColor(_ id: String) -> Color {
        switch id {
        case "spring": return .green
        case "summer": return .orange
        case "autumn": return .brown
        case "winter": return .cyan
        default: return DesignSystem.accent
        }
    }
}