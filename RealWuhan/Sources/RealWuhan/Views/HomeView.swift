import SwiftUI

@MainActor
final class HomeViewModel: ObservableObject {
    @Published var manifest: ContentManifest?
    @Published var bundledContentVersion = "?"
    @Published var isLoading = false
    @Published var errorMessage: String?

    @Published var appVersion: String = {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }()

    var featuredArticle: ArticleSummary? {
        manifest?.latestArticles.first ?? (try? FileCacheStore.shared.loadArticles())?.first
    }

    private let client: ContentClient

    init(client: ContentClient = ContentClient.shared) {
        self.client = client
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        let manifest = await client.bundledManifest()
        self.manifest = manifest
        await applyVersions(from: manifest)
    }

    @MainActor
    private func applyVersions(from manifest: ContentManifest?) async {
        self.bundledContentVersion = await client.bundledContentVersion
    }
}

struct HomeView: View {
    @StateObject private var viewModel = HomeViewModel()
    @StateObject private var searchVM = SearchViewModel()
    @StateObject private var favStore = FavoritesStore.shared
    @StateObject private var favVM = FavoritesViewModel()
    @StateObject private var passport = PassportStore.shared
    @ScaledMetric(relativeTo: .headline) private var sosIconSize: CGFloat = 18
    @Binding var tabSelection: ContentView.Tab
    @Binding var survivalAnchor: String?
    @State private var results = SearchViewModel.SearchResults(articles: [], places: [], tips: [])
    @State private var selectedTip: Tip?
    @State private var showingSOS = false

    var body: some View {
        NavigationStack {
            if searchVM.searchText.isEmpty {
                homeContent
            } else {
                searchResultsView
            }
        }
        .searchable(text: $searchVM.searchText, prompt: "Search articles, places, tips…")
        .task {
            await searchVM.load()
            results = searchVM.search(searchVM.searchText)
            favVM.load()
        }
        .onChange(of: searchVM.searchText) { _, newValue in
            results = searchVM.search(newValue)
        }
        .onChange(of: favStore.items.count) { _, _ in
            favVM.load()
        }
        .sheet(item: $selectedTip) { tip in
            NavigationStack {
                TipDetailView(tip: tip)
            }
        }
        .fullScreenCover(isPresented: $showingSOS) {
            SurvivalSOSView()
        }
    }

    @ViewBuilder
    private var searchResultsView: some View {
        List {
            if !results.articles.isEmpty {
                Section("Articles") {
                    ForEach(results.articles) { article in
                        NavigationLink {
                            ArticleDetailView(article: article)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(article.title)
                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                    .foregroundStyle(DesignSystem.textPrimary)
                                    .lineLimit(2)
                                if let excerpt = searchVM.excerpt(for: article, matching: searchVM.searchText) {
                                    Text(excerpt)
                                        .font(DesignSystem.Typeface.caption)
                                        .foregroundStyle(DesignSystem.textSecondary)
                                        .lineLimit(2)
                                } else {
                                    Text(article.summary)
                                        .font(DesignSystem.Typeface.caption)
                                        .foregroundStyle(DesignSystem.textTertiary)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                }
            }
            if !results.places.isEmpty {
                Section("Places") {
                    ForEach(results.places) { place in
                        NavigationLink {
                            PlaceDetailView(place: place)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(place.name)
                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                    .foregroundStyle(DesignSystem.textPrimary)
                                Text("\(PlaceCategory.displayName(place.category)) · \(place.district)")
                                    .font(DesignSystem.Typeface.caption)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                        }
                    }
                }
            }
            if !results.tips.isEmpty {
                Section("Tips") {
                    ForEach(results.tips) { tip in
                        Button {
                            selectedTip = tip
                        } label: {
                            HStack(spacing: DesignSystem.Space.sm) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tip.title)
                                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                        .foregroundStyle(DesignSystem.textPrimary)
                                    Text(tip.body)
                                        .font(DesignSystem.Typeface.caption)
                                        .foregroundStyle(DesignSystem.textTertiary)
                                        .lineLimit(2)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
            if results.articles.isEmpty && results.places.isEmpty && results.tips.isEmpty {
                #if os(iOS)
                ContentUnavailableView.search(text: searchVM.searchText)
                #else
                ContentUnavailableView("No Results", systemImage: "magnifyingglass")
                #endif
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
        #endif
    }

    private var homeContent: some View {
            ScrollView {
                VStack(spacing: DesignSystem.Space.xl) {
                    sosButton

                    brandLine

                    YangtzeSunsetCard()

                    if let article = viewModel.featuredArticle {
                        featuredCard(article)
                    }

                    quickAccessSection

                    bookmarksSection

                    footerNote
                }
                .padding(.horizontal, DesignSystem.Space.lg)
                .padding(.top, DesignSystem.Space.sm)
                .padding(.bottom, DesignSystem.Space.xxl + 56)
            }
            .modernListBackground()
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.body.weight(.medium))
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .tint(DesignSystem.accent)
                    .accessibilityLabel("Settings")
                }
                #endif
            }
            .task { await viewModel.load() }
    }

    // MARK: - Survival SOS

    /// Prominent red救命卡 entry. This is the one thing a traveller reaches for
    /// in the first minute of a problem, so it sits above everything else.
    private var sosButton: some View {
        Button {
            showingSOS = true
        } label: {
            HStack(spacing: DesignSystem.Space.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: sosIconSize, weight: .heavy))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.white.opacity(0.18)))

                VStack(alignment: .leading, spacing: 1) {
                    Text("SOS · 救命卡")
                        .font(DesignSystem.Typeface.headline.weight(.bold))
                    Text("Allergies · Hospital · Lost · Taxi — works offline")
                        .font(DesignSystem.Typeface.caption2)
                        .opacity(0.9)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .opacity(0.85)
            }
            .foregroundStyle(DesignSystem.textOnEmergency)
            .padding(.horizontal, DesignSystem.Space.md)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous)
                    .fill(DesignSystem.emergencyRed)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier("sosButton")
        .accessibilityLabel("Open Survival SOS card")
        .accessibilityHint("Full-screen bilingual card that works offline")
    }

    // MARK: - Featured

    @ViewBuilder
    private func featuredCard(_ article: ArticleSummary) -> some View {
        NavigationLink {
            ArticleDetailView(article: article)
        } label: {
            featuredCardContent(article)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier("featuredCard")
    }

    @ViewBuilder
    private func featuredCardContent(_ article: ArticleSummary) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            if let cover = article.images?.first {
                BundledArticleImage(path: cover.src, alt: cover.alt)
                    .frame(maxWidth: .infinity)
                    .frame(height: 168)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous))
                    .accessibilityHidden(true)
            }

            HStack(spacing: DesignSystem.Space.xs) {
                Rectangle()
                    .fill(DesignSystem.accent)
                    .frame(width: 18, height: 2)
                Text("FEATURED")
                    .font(DesignSystem.Typeface.overline)
                    .tracking(1.6)
                    .foregroundStyle(DesignSystem.accent)
            }

            Text(article.title)
                .font(DesignSystem.Typeface.title2)
                .foregroundStyle(DesignSystem.textPrimary)
                .lineLimit(3)
                // 22pt 的展示级标题在 320pt 屏上三行也读不完一句英文标题；
                // 允许收紧并留 0.8 的下限，比裁掉后半句更好读。
                .allowsTightening(true)
                .minimumScaleFactor(0.8)

            Text(article.summary)
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textSecondary)
                .lineLimit(3)
                .allowsTightening(true)

            Rectangle()
                .fill(DesignSystem.divider)
                .frame(height: 0.5)
                .padding(.top, DesignSystem.Space.xs)

            HStack(spacing: DesignSystem.Space.sm) {
                Text(FormattingHelpers.shortDateString(from: article.publishedAt))
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textTertiary)

                Spacer()

                HStack(spacing: 4) {
                    Text("Read the story")
                    Image(systemName: "chevron.right")
                }
                .font(DesignSystem.Typeface.caption.weight(.semibold))
                .foregroundStyle(DesignSystem.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignSystem.Space.lg)
        .nothingCard()
    }

    // MARK: - Brand line

    /// The photo hero used to sit directly above the featured card, so the first
    /// screen was two stacked skyline shots and no actual content. The slogan
    /// survives as a single quiet line.
    private var brandLine: some View {
        HStack(spacing: DesignSystem.Space.xs) {
            Text("WUHAN · CHINA")
                .font(DesignSystem.Typeface.overline)
                .tracking(1.8)
                .foregroundStyle(DesignSystem.accent)
            Rectangle()
                .fill(DesignSystem.divider)
                .frame(width: 14, height: 1)
            Text("The city between two rivers")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Quick access

    @ViewBuilder
    private var quickAccessSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Quick tasks")

            // 2×2 横向图文卡：SE 2 上每张约 158.5pt，标题与副标题完整显示，
            // 不再把四张竖卡硬塞进一行。四个入口都是具体任务，不再重复底栏
            // 的 Stories / Places / Survival 三个整页 Tab。
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: DesignSystem.Space.sm),
                    GridItem(.flexible(), spacing: DesignSystem.Space.sm),
                ],
                spacing: DesignSystem.Space.sm
            ) {
                NavigationLink {
                    HomeOfflineMapView()
                } label: {
                    quickTileLabel(icon: "map", title: "Offline Map", subtitle: "City map, no signal")
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("home.offlineMap")

                quickTaskTile(
                    icon: "creditcard",
                    title: "Pay & SIM",
                    subtitle: "eSIM, Alipay, cash",
                    anchor: "internet",
                    identifier: "home.paySim"
                )

                quickTaskTile(
                    icon: "tram.fill",
                    title: "Metro",
                    subtitle: "Lines and stations",
                    anchor: "metro",
                    identifier: "home.metro"
                )

                NavigationLink {
                    WuhanPassportView()
                } label: {
                    quickTileLabel(icon: "seal", title: "Passport", subtitle: passportSubtitle)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("home.passport")
            }
        }
    }

    private var passportSubtitle: String {
        passport.count == 0 ? "Collect stamps" : "\(passport.count) stamp\(passport.count == 1 ? "" : "s")"
    }

    /// Jumps into the Survival tab at the matching section instead of opening
    /// another copy of the tab.
    private func quickTaskTile(
        icon: String,
        title: String,
        subtitle: String,
        anchor: String,
        identifier: String
    ) -> some View {
        Button {
            Haptic.selection()
            survivalAnchor = anchor
            tabSelection = .survival
        } label: {
            quickTileLabel(icon: icon, title: title, subtitle: subtitle)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier(identifier)
    }

    private func quickTileLabel(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(DesignSystem.accent)
                .frame(width: 40, height: 40)
                .background(Circle().fill(DesignSystem.accentLight))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .nothingCard(cornerRadius: DesignSystem.Radius.md)
    }

    // MARK: - Footer

    @ViewBuilder
    private var footerNote: some View {
        VStack(spacing: 6) {
            Text("Curated by locals · Works completely offline")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textTertiary)
            Text("Wuhan, Hubei · v\(viewModel.appVersion) · content \(viewModel.bundledContentVersion)")
                .font(DesignSystem.Typeface.caption2)
                .foregroundStyle(DesignSystem.textTertiary.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, DesignSystem.Space.sm)
    }

    // MARK: - Bookmarks section

    @ViewBuilder
    private var bookmarksSection: some View {
        if !favStore.isEmpty {
            VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                DesignSystem.sectionLabel("Bookmarks")

                VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                    ForEach(favStore.recentItems) { item in
                        HStack(spacing: DesignSystem.Space.sm) {
                            bookmarkDestination(item)
                            Button {
                                favStore.remove(item.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel("Remove bookmark")
                        }
                    }

                    if favStore.totalCount > 5 {
                        NavigationLink {
                            BookmarksListView()
                        } label: {
                            Text("View all (\(favStore.totalCount))")
                                .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
    }

    /// Home bookmarks used to be display-only rows. Resolve each favourite back
    /// to the bundled item and push the same detail screen the tab uses.
    @ViewBuilder
    private func bookmarkDestination(_ item: FavoriteItem) -> some View {
        if let article = favVM.article(for: item) {
            NavigationLink {
                ArticleDetailView(article: article)
            } label: {
                bookmarkLabel(item)
            }
            .buttonStyle(PressScaleButtonStyle())
        } else if let place = favVM.place(for: item) {
            NavigationLink {
                PlaceDetailView(place: place)
            } label: {
                bookmarkLabel(item)
            }
            .buttonStyle(PressScaleButtonStyle())
        } else if let tip = favVM.tip(for: item) {
            NavigationLink {
                TipDetailView(tip: tip)
            } label: {
                bookmarkLabel(item)
            }
            .buttonStyle(PressScaleButtonStyle())
        } else {
            bookmarkLabel(item)
        }
    }

    private func bookmarkLabel(_ item: FavoriteItem) -> some View {
        HStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: iconForFavoriteType(item.type))
                .font(.caption)
                .foregroundStyle(DesignSystem.textTertiary)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                    .foregroundStyle(DesignSystem.textPrimary)
                    .lineLimit(1)
                Text(item.summary)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }

    private func iconForFavoriteType(_ type: FavoriteItem.FavoriteType) -> String {
        switch type {
        case .article: return "book"
        case .place: return "mappin"
        case .tip: return "lightbulb"
        }
    }
}

// MARK: - Offline Map shortcut

/// Task-first entry from the home grid: the bundled city map, no filters or
/// tab-switching. Pin taps still land on PlaceDetailView.
private struct HomeOfflineMapView: View {
    @StateObject private var viewModel = PlacesViewModel()
    @StateObject private var locationService = LocationService.shared
    @State private var selectedPlace: Place?
    @State private var recenterRequest: UUID?
    @State private var showingLocationHint = false
    @State private var wantsRecenter = false

    var body: some View {
        WuhanOfflineMapView(
            places: viewModel.places,
            userLocation: locationService.userLocation,
            recenterRequest: recenterRequest
        ) { place in
            selectedPlace = place
        }
        .ignoresSafeArea(edges: .bottom)
        .overlay(alignment: .bottomTrailing) {
            Button {
                recenter()
            } label: {
                Image(systemName: "location.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(DesignSystem.accent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(DesignSystem.surface))
                    .overlay(Circle().stroke(DesignSystem.hairline, lineWidth: 1))
                    .shadow(color: Color(hex: "3A2E24").opacity(0.14), radius: 6, y: 2)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Recenter on my location")
            .padding(DesignSystem.Space.md)
        }
        .overlay(alignment: .top) {
            if showingLocationHint {
                Text("Location is unavailable. Turn it on in Settings or try again near a window.")
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                            .fill(DesignSystem.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                            .stroke(DesignSystem.hairline, lineWidth: 0.5)
                    )
                    .padding(.horizontal, DesignSystem.Space.lg)
                    .padding(.top, DesignSystem.Space.sm)
            }
        }
        .navigationTitle("Offline Map")
        .navigationBarTitleDisplayMode(.inline)
        #if os(iOS)
        .navigationDestination(item: $selectedPlace) { place in
            PlaceDetailView(place: place)
        }
        #endif
        .task { await viewModel.load() }
        .onChange(of: locationService.userLocation) { _, newValue in
            guard newValue != nil else { return }
            showingLocationHint = false
            // First fix after a recenter tap: center the map as soon as the
            // coordinate arrives instead of making the user tap a second time.
            if wantsRecenter {
                wantsRecenter = false
                recenterRequest = UUID()
            }
        }
        .onChange(of: locationService.isRequesting) { _, requesting in
            if !requesting, locationService.userLocation == nil, wantsRecenter {
                wantsRecenter = false
                showingLocationHint = true
            }
        }
        .onChange(of: locationService.authorizationStatus) { _, status in
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                if locationService.userLocation == nil, wantsRecenter {
                    locationService.requestOneShotFix()
                }
            case .denied, .restricted:
                let asked = wantsRecenter
                wantsRecenter = false
                if asked { showingLocationHint = true }
            default:
                break
            }
        }
    }

    private func recenter() {
        if locationService.userLocation != nil {
            wantsRecenter = false
            showingLocationHint = false
            recenterRequest = UUID()
            return
        }
        switch locationService.authorizationStatus {
        case .denied, .restricted:
            wantsRecenter = false
            showingLocationHint = true
        case .notDetermined:
            wantsRecenter = true
            showingLocationHint = false
            locationService.requestPermission()
        case .authorizedWhenInUse, .authorizedAlways:
            wantsRecenter = true
            showingLocationHint = false
            locationService.requestOneShotFix()
        @unknown default:
            wantsRecenter = false
            showingLocationHint = true
        }
    }
}
