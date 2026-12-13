import SwiftUI

struct InternetGuideView: View {
    @StateObject private var viewModel = InternetGuideViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Internet Guide")

            if viewModel.isLoading {
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading guide…")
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
                            internetGuideSectionDetail(section)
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
    private func internetGuideSectionDetail(_ section: InternetGuideSection) -> some View {
        List {
            ForEach(section.items) { item in
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    Text(item.title)
                        .font(DesignSystem.Typeface.headline)
                        .foregroundStyle(DesignSystem.textPrimary)

                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textTertiary)
                    }

                    Text(item.body)
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let steps = item.steps, !steps.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                            Text("Steps:")
                                .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                                .foregroundStyle(DesignSystem.textPrimary)
                            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                                HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                                    Text("\(index + 1).")
                                        .font(DesignSystem.Typeface.subheadline)
                                        .foregroundStyle(DesignSystem.accent)
                                        .frame(width: 20, alignment: .leading)
                                    Text(step)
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
}