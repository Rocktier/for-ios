import SwiftUI

struct SettingsView: View {
    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DesignSystem.Space.xl) {
                    contentSection
                    photoCreditsSection
                    aboutSection
                }
                .padding(.horizontal, DesignSystem.Space.lg)
                .padding(.top, DesignSystem.Space.sm)
                .padding(.bottom, DesignSystem.Space.xxl)
            }
            .navigationTitle("Settings")
            .modernListBackground()
            .task { await viewModel.loadInitialVersions() }
        }
    }

    // MARK: - Content section

    @ViewBuilder
    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            DesignSystem.sectionLabel("Bundled content")

            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                Text("All articles, maps and audio are bundled in the app for offline use.")
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.textSecondary)
            }
            .padding(DesignSystem.Space.lg)

            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                settingsRow(title: "Content version", value: viewModel.contentVersion)
            }
            .padding(DesignSystem.Space.lg)
            .nothingCard(cornerRadius: DesignSystem.Radius.md)
        }
    }

    private func settingsRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(DesignSystem.Typeface.subheadline)
                .foregroundStyle(DesignSystem.textSecondary)
            Spacer()
            Text(value)
                .font(DesignSystem.Typeface.subheadline.weight(.medium))
                .foregroundStyle(DesignSystem.textSecondary)
        }
    }

    // MARK: - Photo credits

    /// The passport photographs are Commons files under attribution licences, and
    /// the app is fully offline — so the credit list is compiled in by
    /// `scripts/fetch_place_photos.py` rather than fetched from a website.
    @State private var showingPhotoCredits = false

    @ViewBuilder
    private var photoCreditsSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Photographs")

            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                Text("\(PlacePhotoCredits.all.count) passport photos come from Wikimedia Commons under free licences.")
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.textSecondary)

                Button(showingPhotoCredits ? "Hide credits" : "Show photo credits") {
                    withAnimation(.snappy) { showingPhotoCredits.toggle() }
                }
                .font(DesignSystem.Typeface.subheadline.weight(.medium))
                .foregroundStyle(DesignSystem.accent)
                .accessibilityIdentifier("settings.photoCredits")

                if showingPhotoCredits {
                    ForEach(PlacePhotoCredits.all) { credit in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(credit.fileTitle)
                                .font(DesignSystem.Typeface.caption.weight(.medium))
                                .foregroundStyle(DesignSystem.textPrimary)
                            Text("\(credit.author) · \(credit.license)")
                                .font(DesignSystem.Typeface.caption2)
                                .foregroundStyle(DesignSystem.textTertiary)
                            if let url = credit.url {
                                Link("File page", destination: url)
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.accent)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .padding(DesignSystem.Space.lg)
            .nothingCard(cornerRadius: DesignSystem.Radius.md)
        }
    }

    // MARK: - About

    @ViewBuilder
    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("About")

            VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                Text("RealWuhan")
                    .font(DesignSystem.Typeface.headline)
                    .foregroundStyle(DesignSystem.textPrimary)
                Text("An offline city companion for travelers in Wuhan. All articles, places and guides are bundled in the app; no connection is required.")
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)

                HStack {
                    Text("Version")
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textSecondary)
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.top, DesignSystem.Space.xs)
            }
            .padding(DesignSystem.Space.lg)
            .nothingCard()
        }
    }
}
