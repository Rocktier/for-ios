import SwiftUI

struct FoodGuideView: View {
    @StateObject private var viewModel = FoodGuideViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Food Guide")

            if viewModel.isLoading {
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading food guide…")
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
                    ForEach(viewModel.sections) { section in
                        NavigationLink {
                            foodSectionDetail(section)
                        } label: {
                            HStack {
                                Image(systemName: section.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(DesignSystem.accent)
                                    .frame(width: 28)
                                Text(section.title)
                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                    .foregroundStyle(DesignSystem.textPrimary)
                                Spacer()
                                let count = section.items.count
                                Text("\(count)")
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
        .task { viewModel.load() }
    }

    @ViewBuilder
    private func foodSectionDetail(_ section: FoodSection) -> some View {
        List {
            ForEach(section.items) { item in
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    HStack {
                        Text(item.title)
                            .font(DesignSystem.Typeface.headline)
                            .foregroundStyle(DesignSystem.textPrimary)
                        Spacer()
                        if let price = item.priceRange {
                            Text(price)
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.warmAmber)
                        }
                    }

                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textTertiary)
                    }

                    if let spice = item.spiceLevel {
                        HStack(spacing: DesignSystem.Space.xs) {
                            Image(systemName: "flame.fill")
                                .font(.caption2)
                                .foregroundStyle(spiceColor(spice))
                            Text(spice)
                                .font(DesignSystem.Typeface.caption2)
                                .foregroundStyle(spiceColor(spice))
                        }
                    }

                    Text(item.body)
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let tips = item.tips, !tips.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                            Text("Tips:")
                                .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                                .foregroundStyle(DesignSystem.textPrimary)
                            ForEach(Array(tips.enumerated()), id: \.offset) { index, tip in
                                HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                                    Text("\(index + 1).")
                                        .font(DesignSystem.Typeface.subheadline)
                                        .foregroundStyle(DesignSystem.accent)
                                        .frame(width: 20, alignment: .leading)
                                    Text(tip)
                                        .font(DesignSystem.Typeface.subheadline)
                                        .foregroundStyle(DesignSystem.textSecondary)
                                }
                            }
                        }
                        .padding(.top, DesignSystem.Space.xs)
                    }
                }
                .padding(.vertical, DesignSystem.Space.sm)
            }
        }
        .listStyle(.insetGrouped)
        .modernListBackground()
        .navigationTitle(section.title)
    }

    private func spiceColor(_ level: String) -> Color {
        switch level {
        case "None": return .gray
        case "Mild": return DesignSystem.warmAmber
        case "Medium": return DesignSystem.warmRed
        case "Spicy": return .red
        default: return DesignSystem.textSecondary
        }
    }
}