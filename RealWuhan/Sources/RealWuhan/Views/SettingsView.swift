import SwiftUI

struct SettingsView: View {
    @StateObject private var viewModel = SettingsViewModel()
    @State private var network = NetworkStatus.shared
    @State private var showingOfflineAlert = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Pushed with `NavigationLink` from Home, so it must not own a second
        // navigation stack — that nested stack dropped the back button and
        // trapped the user on Settings.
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
        .environment(\.openURL, FormattingHelpers.offlineOpenURLAction(isOffline: network.isOffline) {
            showingOfflineAlert = true
        })
        .alert("Offline", isPresented: $showingOfflineAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This link needs the internet. Everything else in RealWuhan works offline.")
        }
        .task { await viewModel.loadInitialVersions() }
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

    /// The passport photographs are compiled in by `scripts/fetch_place_photos.py`
    /// (Wikimedia Commons, attribution licences) and `scripts/ingest_place_photos.py`
    /// (web-sourced, labelled as such). The app is fully offline, so nothing here can
    /// be fetched at runtime — and a photo whose licence is unknown has to be described
    /// honestly rather than left out of the list.
    @State private var showingPhotoCredits = false

    @ViewBuilder
    private var photoCreditsSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Photographs")

            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                Text("\(PlacePhotoCredits.commons.count) passport photos come from Wikimedia Commons under free licences.")
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.textSecondary)

                Button(showingPhotoCredits ? "Hide credits" : "Show photo credits") {
                    if reduceMotion {
                        showingPhotoCredits.toggle()
                    } else {
                        withAnimation(.snappy) { showingPhotoCredits.toggle() }
                    }
                }
                .font(DesignSystem.Typeface.subheadline.weight(.medium))
                .foregroundStyle(DesignSystem.accent)
                .accessibilityIdentifier("settings.photoCredits")

                if showingPhotoCredits {
                    ForEach(PlacePhotoCredits.commons) { credit in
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

                    // These are not free-licensed, so the screen says what they are
                    // instead of hiding it behind the Commons list.
                    if !PlacePhotoCredits.webSourced.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                            Text("\(PlacePhotoCredits.webSourced.count) photos were collected from public websites because no freely licensed photograph of that place could be found. Copyright stays with the original photographer; each one is shown only to mark the spot. If one of these is yours and should come out, contact us at realwuhan.com.")
                                .font(DesignSystem.Typeface.footnote)
                                .foregroundStyle(DesignSystem.textSecondary)
                                .accessibilityIdentifier("settings.photoCredits.webNote")

                            ForEach(PlacePhotoCredits.webSourced) { credit in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(credit.placeName.isEmpty ? credit.fileTitle : credit.placeName)
                                        .font(DesignSystem.Typeface.caption.weight(.medium))
                                        .foregroundStyle(DesignSystem.textPrimary)
                                    Text(credit.note)
                                        .font(DesignSystem.Typeface.caption2)
                                        .foregroundStyle(DesignSystem.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .padding(.top, DesignSystem.Space.xs)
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
