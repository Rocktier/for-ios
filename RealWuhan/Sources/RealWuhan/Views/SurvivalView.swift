import SwiftUI

/// One cross-module search result. `destination` is erased so results from
/// different modules can share a single `ForEach` in the search view.
private struct SurvivalSearchHit: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let destination: AnyView
}

private struct SurvivalSearchGroup: Identifiable {
    let module: String
    let hits: [SurvivalSearchHit]
    var id: String { module }
}

@MainActor
final class SurvivalViewModel: ObservableObject {
    @Published var tips: [Tip] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var searchQuery = ""
    private let repository: TipRepository

    init(repository: TipRepository = BundledTipRepository(
        client: .shared,
        cache: .shared
    )) {
        self.repository = repository
    }

    var filteredTips: [Tip] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return sortedTips }
        return sortedTips.filter { tip in
            tip.title.lowercased().contains(query) ||
            tip.body.lowercased().contains(query) ||
            tip.category.lowercased().contains(query)
        }
    }

    var hasSearchText: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var sortedTips: [Tip] {
        let order = ["high": 0, "medium": 1, "low": 2]
        return tips.sorted { (order[$0.priority.lowercased()] ?? 3) < (order[$1.priority.lowercased()] ?? 3) }
    }

    func loadBundled() async {
        tips = (try? await repository.offlineFirstTips()) ?? []
        errorMessage = nil
    }

    func load() async { await loadBundled() }
}

struct SurvivalView: View {
    @Binding var jumpToAnchor: String?
    @StateObject private var viewModel = SurvivalViewModel()
    @StateObject private var metroVM = MetroViewModel()
    @StateObject private var phraseVM = PhrasebookViewModel()
    @State private var fullScreenPhrase: Phrase?
    @StateObject private var favStore = FavoritesStore.shared
    @StateObject private var internetVM = InternetGuideViewModel()
    @StateObject private var foodVM = FoodGuideViewModel()
    @StateObject private var weatherVM = WeatherGuideViewModel()
    @State private var network = NetworkStatus.shared
    @State private var showingSOS = false
    @State private var showingOfflineAlert = false
    @State private var emergencyTaxiPlace: Place?
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let offlineDialMessage = "Dialing needs a cellular connection — turn Airplane Mode off first."

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: DesignSystem.Space.md) {
                    sosEntryButton

                    Group {
                        if viewModel.hasSearchText {
                            searchResultsView
                        } else {
                            VStack(spacing: DesignSystem.Space.xl) {
                                scenarioGrid(proxy: proxy)
                                metroSection.id("metro")
                                phrasesSection
                                internetSection.id("internet")
                                foodSection
                                weatherSection.id("weather")
                                emergencyContactsSection.id("emergency")
                                currencySection.id("currency")
                                cultureSection
                                moreToolsSection
                                tipsSection
                            }
                        }
                    }
                }
                .padding(.horizontal, DesignSystem.Space.lg)
                .padding(.top, DesignSystem.Space.sm)
                .padding(.bottom, DesignSystem.Space.xxl + 56)
            }
            // `onChange` never fires for a value that was already set when the view was
            // created, so the first onboarding jump into a Survival tab the user had never
            // opened was silently dropped. `task(id:)` runs on appear and on every change.
            .task(id: jumpToAnchor) {
                guard let anchor = jumpToAnchor else { return }
                // An onboarding jump must show the full page, not search results.
                viewModel.searchQuery = ""
                jumpToAnchor = nil
                try? await Task.sleep(nanoseconds: 150_000_000)
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                    proxy.scrollTo(anchor, anchor: .top)
                }
            }
            }
            .modernListBackground()
            #if os(iOS)
            .searchable(text: $viewModel.searchQuery, placement: .navigationBarDrawer, prompt: "Search tips")
            #else
            .searchable(text: $viewModel.searchQuery, prompt: "Search tips")
            #endif
            .task { await viewModel.load() }
            .task { metroVM.load() }
            .task { phraseVM.load() }
            .task { internetVM.load() }
            .task { foodVM.load() }
            .task { weatherVM.load() }
            .fullScreenCover(isPresented: $showingSOS) {
                SurvivalSOSView()
            }
            .alert("Offline", isPresented: $showingOfflineAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(Self.offlineDialMessage)
            }
        }
    }

    // MARK: - SOS entry

    /// Pinned above every module so the救命卡 is one tap from anywhere on the
    /// Survival tab, even while search results are showing.
    private var sosEntryButton: some View {
        Button {
            showingSOS = true
        } label: {
            HStack(spacing: DesignSystem.Space.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 18, weight: .heavy))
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
        .accessibilityIdentifier("survival.sos")
        .accessibilityLabel("Open Survival SOS card")
        .accessibilityHint("Full-screen bilingual card that works offline")
    }

    // MARK: - Cross-module search

    /// Flattens hits from every Survival module into grouped results. The
    /// search bar used to filter only the bottom Tips list, so anything in
    /// Metro / Phrases / Internet / Food / Weather / Emergency / Culture was
    /// unreachable from search. All data is bundled, so this stays offline.
    private var searchGroups: [SurvivalSearchGroup] {
        let query = viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return [] }
        var groups: [SurvivalSearchGroup] = []

        // Metro: match line name or any station (English or Chinese).
        let metroHits = metroVM.lines.compactMap { line -> SurvivalSearchHit? in
            let stationMatch = line.stations.first { station in
                station.name.lowercased().contains(query) || station.nameZh.contains(query)
            }
            guard line.name.lowercased().contains(query) ||
                    line.nameZh.contains(query) || stationMatch != nil else { return nil }
            let subtitle = stationMatch.map { "\($0.name) · \($0.nameZh)" } ?? line.nameZh
            return SurvivalSearchHit(
                id: "metro-\(line.id)",
                title: line.name,
                subtitle: subtitle,
                destination: AnyView(metroLineDetail(line))
            )
        }
        if !metroHits.isEmpty { groups.append(SurvivalSearchGroup(module: "Transport", hits: metroHits)) }

        // Phrases: match English, Chinese or pinyin.
        let phraseHits = phraseVM.phrases.compactMap { phrase -> SurvivalSearchHit? in
            guard phrase.english.lowercased().contains(query) ||
                    phrase.chinese.contains(query) ||
                    phrase.pinyin.lowercased().contains(query) else { return nil }
            return SurvivalSearchHit(
                id: "phrase-\(phrase.id)",
                title: phrase.english,
                subtitle: "\(phrase.chinese) · \(phrase.pinyin)",
                destination: AnyView(phraseDetail(phrase))
            )
        }
        if !phraseHits.isEmpty { groups.append(SurvivalSearchGroup(module: "Phrasebook", hits: Array(phraseHits.prefix(20)))) }

        // Internet guide: section title, item title / subtitle / body / steps.
        let internetHits = internetVM.sections.flatMap { section in
            section.items.compactMap { item -> SurvivalSearchHit? in
                let haystack = ([section.title, item.title, item.subtitle ?? "", item.body] + (item.steps ?? []))
                    .joined(separator: " ").lowercased()
                guard haystack.contains(query) else { return nil }
                return SurvivalSearchHit(
                    id: "internet-\(item.id)",
                    title: item.title,
                    subtitle: item.subtitle ?? section.title,
                    destination: AnyView(internetGuideSectionDetail(section))
                )
            }
        }
        if !internetHits.isEmpty { groups.append(SurvivalSearchGroup(module: "Internet Guide", hits: Array(internetHits.prefix(20)))) }

        // Food guide: section title, item title / subtitle / body / tips.
        let foodHits = foodVM.sections.flatMap { section in
            section.items.compactMap { item -> SurvivalSearchHit? in
                let haystack = ([section.title, item.title, item.subtitle ?? "", item.body] + (item.tips ?? []))
                    .joined(separator: " ").lowercased()
                guard haystack.contains(query) else { return nil }
                return SurvivalSearchHit(
                    id: "food-\(item.id)",
                    title: item.title,
                    subtitle: item.subtitle ?? section.title,
                    destination: AnyView(foodSectionDetail(section))
                )
            }
        }
        if !foodHits.isEmpty { groups.append(SurvivalSearchGroup(module: "Food Guide", hits: Array(foodHits.prefix(20)))) }

        // Emergency contacts: name / phone / address (English or Chinese). "Hospital" must surface.
        let emergencyHits = EmergencyContacts.filter { contact in
            contact.name.lowercased().contains(query) ||
                contact.address.lowercased().contains(query) ||
                contact.phone.contains(query) ||
                (contact.nameZh?.lowercased().contains(query) ?? false) ||
                (contact.addressZh?.contains(query) ?? false)
        }.map { contact in
            SurvivalSearchHit(
                id: "emergency-\(contact.id)",
                title: contact.name,
                subtitle: "\(contact.phone) · \(contact.address)",
                destination: AnyView(emergencyContactDetail(contact))
            )
        }
        if !emergencyHits.isEmpty { groups.append(SurvivalSearchGroup(module: "Emergency", hits: emergencyHits)) }

        // Weather seasons and general tips.
        let seasonHits = weatherVM.seasons.compactMap { season -> SurvivalSearchHit? in
            let haystack = ([season.name, season.description, season.clothingAdvice] + season.pros + season.cons + season.tips + (season.specialEvents ?? []))
                .joined(separator: " ").lowercased()
            guard haystack.contains(query) else { return nil }
            return SurvivalSearchHit(
                id: "weather-\(season.id)",
                title: season.name,
                subtitle: "\(season.months) · \(season.temperatureRange)",
                destination: AnyView(weatherSeasonDetail(season))
            )
        }
        let weatherGeneralHits = weatherVM.generalTips.enumerated().compactMap { pair -> SurvivalSearchHit? in
            let index = pair.offset
            let tip = pair.element
            guard tip.lowercased().contains(query) else { return nil }
            return SurvivalSearchHit(
                id: "weather-tip-\(index)",
                title: tip,
                subtitle: "General tip",
                destination: AnyView(WeatherGuideView())
            )
        }
        let allWeather = seasonHits + weatherGeneralHits
        if !allWeather.isEmpty { groups.append(SurvivalSearchGroup(module: "Weather", hits: Array(allWeather.prefix(20)))) }

        // Culture tips.
        let cultureHits = CultureTips.compactMap { tip -> SurvivalSearchHit? in
            let haystack = ([tip.title, tip.category] + tip.tips).joined(separator: " ").lowercased()
            guard haystack.contains(query) else { return nil }
            return SurvivalSearchHit(
                id: "culture-\(tip.id)",
                title: tip.title,
                subtitle: tip.category,
                destination: AnyView(cultureTipDetail(tip))
            )
        }
        if !cultureHits.isEmpty { groups.append(SurvivalSearchGroup(module: "Culture", hits: cultureHits)) }

        // Survival tips (already filtered by the view model).
        let tipHits = viewModel.filteredTips.map { tip in
            SurvivalSearchHit(
                id: "tip-\(tip.id)",
                title: tip.title,
                subtitle: PlaceCategory.displayName(tip.category),
                destination: AnyView(TipDetailView(tip: tip))
            )
        }
        if !tipHits.isEmpty { groups.append(SurvivalSearchGroup(module: "Survival Tips", hits: Array(tipHits.prefix(20)))) }

        return groups
    }

    private var hasAnySearchHit: Bool { !searchGroups.isEmpty }

    @ViewBuilder
    private var searchResultsView: some View {
        if hasAnySearchHit {
            VStack(alignment: .leading, spacing: DesignSystem.Space.xl) {
                ForEach(searchGroups) { group in
                    VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                        DesignSystem.sectionLabel(group.module)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(group.hits) { hit in
                                NavigationLink { hit.destination } label: {
                                    HStack(spacing: DesignSystem.Space.sm) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(hit.title)
                                                .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                                .foregroundStyle(DesignSystem.textPrimary)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Text(hit.subtitle)
                                                .font(DesignSystem.Typeface.caption)
                                                .foregroundStyle(DesignSystem.textTertiary)
                                                .lineLimit(2)
                                        }
                                        Spacer(minLength: DesignSystem.Space.xs)
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                            .foregroundStyle(DesignSystem.textTertiary)
                                    }
                                    .padding(.vertical, DesignSystem.Space.sm)
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                        .padding(.horizontal, DesignSystem.Space.lg)
                        .nothingCard()
                    }
                }
            }
        } else {
            #if os(iOS)
            if #available(iOS 17.0, *) {
                ContentUnavailableView.search(text: viewModel.searchQuery)
            } else {
                searchEmptyState
            }
            #else
            searchEmptyState
            #endif
        }
    }

    @ViewBuilder
    private func phraseDetail(_ phrase: Phrase) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            Text(phrase.english)
                .font(DesignSystem.Typeface.title2)
            Text(phrase.chinese)
                .font(DesignSystem.Typeface.headline)
            Text(phrase.pinyin)
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textSecondary)
            Button {
                phraseVM.speak(phrase)
            } label: {
                Label("Speak", systemImage: "speaker.wave.2.fill")
            }
            .tint(DesignSystem.accent)
        }
        .padding(DesignSystem.Space.lg)
        .navigationTitle("Phrase")
    }

    @ViewBuilder
    private func emergencyContactDetail(_ contact: EmergencyContact) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                Label(contact.name, systemImage: contact.icon)
                    .font(DesignSystem.Typeface.title2)
                if let nameZh = contact.nameZh, !nameZh.isEmpty {
                    Text(nameZh)
                        .font(DesignSystem.Typeface.headline)
                        .foregroundStyle(DesignSystem.textPrimary)
                }
                Text(contact.address)
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)
                if let addressZh = contact.addressZh, !addressZh.isEmpty {
                    Text(addressZh)
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                HStack(spacing: DesignSystem.Space.sm) {
                    // 强解包的 tel: URL 在 phone 没有数字时直接崩（URL(string: "tel:") == nil）。
                    // 号码一律走 EmergencyContact.dialURL，取不到就把这一行降级成纯文本。
                    if contact.dialURL != nil {
                        Button {
                            dial(contact.phone)
                        } label: {
                            Label(contact.phone, systemImage: "phone.fill")
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .tint(DesignSystem.accent)
                        .accessibilityIdentifier("emergencyCall.\(contact.id)")
                    } else {
                        Label("No dialable number", systemImage: "phone.circle")
                            .font(DesignSystem.Typeface.subheadline)
                            .foregroundStyle(DesignSystem.textTertiary)
                    }

                    // Same one-tap driver card as the Emergency Contacts list.
                    if let place = contact.taxiPlace {
                        Button {
                            Haptic.selection()
                            emergencyTaxiPlace = place
                        } label: {
                            Label("Taxi", systemImage: "car.fill")
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .tint(DesignSystem.accent)
                        .accessibilityLabel("Open taxi card for \(contact.name)")
                        .accessibilityIdentifier("emergencyTaxi.\(contact.id)")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DesignSystem.Space.lg)
        }
        .navigationTitle(contact.name)
        .fullScreenCover(item: $emergencyTaxiPlace) { place in
            TaxiCardView(place: place)
        }
    }

    @ViewBuilder
    private func weatherSeasonDetail(_ season: SeasonInfo) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                Text(season.name).font(DesignSystem.Typeface.title2)
                Text("\(season.months) · \(season.temperatureRange)")
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.textSecondary)
                Text(season.description)
                    .font(DesignSystem.Typeface.body)
                ForEach(season.tips, id: \.self) { tip in
                    Label(tip, systemImage: "checkmark.circle")
                        .font(DesignSystem.Typeface.subheadline)
                }
            }
            .padding(DesignSystem.Space.lg)
        }
        .navigationTitle(season.name)
    }

    @ViewBuilder
    private func cultureTipDetail(_ tip: CultureTip) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                Text(tip.title).font(DesignSystem.Typeface.title2)
                Text(tip.category)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textTertiary)
                ForEach(tip.tips, id: \.self) { detail in
                    Label(detail, systemImage: "circle.fill")
                        .font(DesignSystem.Typeface.subheadline)
                }
            }
            .padding(DesignSystem.Space.lg)
        }
        .navigationTitle(tip.title)
    }

    // MARK: - Scenario grid

    /// Four arrival-day jobs, one tap away. The page still holds every other
    /// tool below; this only removes the scroll hunt for the first hour in
    /// China.
    private func scenarioGrid(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Start here")

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: DesignSystem.Space.sm),
                          GridItem(.flexible(), spacing: DesignSystem.Space.sm)],
                spacing: DesignSystem.Space.sm
            ) {
                scenarioTile("Arrival & SIM", icon: "wifi", anchor: "internet", proxy: proxy)
                // Payments guide lives inside the Internet Guide section, so
                // this lands where the payment setup lives rather than at the
                // converter buried below Emergency.
                scenarioTile("Pay & Money", icon: "creditcard", anchor: "internet", proxy: proxy)
                scenarioTile("Metro & Taxi", icon: "tram.fill", anchor: "metro", proxy: proxy)
                // SOS opens the救命卡 directly — that is the first-hour action,
                // not a scroll hunt through the contacts list.
                scenarioTile("Emergency & SOS", icon: "sos") {
                    showingSOS = true
                }
            }
        }
    }

    private func scenarioTile(
        _ title: String,
        icon: String,
        anchor: String,
        proxy: ScrollViewProxy
    ) -> some View {
        scenarioTileButton(title, icon: icon, hint: "Jumps to this section") {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                proxy.scrollTo(anchor, anchor: .top)
            }
        }
    }

    private func scenarioTile(
        _ title: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        scenarioTileButton(title, icon: icon, hint: "Opens this tool", action: action)
    }

    private func scenarioTileButton(
        _ title: String,
        icon: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DesignSystem.Space.sm) {
                Image(systemName: icon)
                    .font(.body.weight(.medium))
                    .foregroundStyle(DesignSystem.accent)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(DesignSystem.accentLight))
                Text(title)
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, DesignSystem.Space.md)
            .padding(.vertical, DesignSystem.Space.sm)
            .nothingCard(cornerRadius: DesignSystem.Radius.md)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityHint(hint)
    }

    // MARK: - Metro section

    @ViewBuilder
    private var metroSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Transport")
            DesignSystem.packBand("rw-hero-transport")


            if metroVM.isLoading {
                LoadingSkeleton(rows: 3)
            } else if let error = metroVM.errorMessage {
                ErrorRetryView(message: error) {
                    metroVM.load()
                }
            } else {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    ForEach(metroVM.lines) { line in
                        NavigationLink {
                            metroLineDetail(line)
                        } label: {
                            HStack {
                                Circle()
                                    .fill(line.color)
                                    .frame(width: 12, height: 12)
                                Text(line.name)
                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                    .foregroundStyle(DesignSystem.textPrimary)
                                Text(line.nameZh)
                                    .font(DesignSystem.Typeface.caption)
                                    .foregroundStyle(DesignSystem.textTertiary)
                                Spacer()
                                Text("\(line.stations.count) stations")
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
    }

    @ViewBuilder
    private func metroLineDetail(_ line: MetroLine) -> some View {
        List {
            Section {
                ForEach(line.stations) { station in
                    HStack {
                        Circle()
                            .fill(line.color)
                            .frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(station.name)
                                .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                .foregroundStyle(DesignSystem.textPrimary)
                            Text(station.nameZh)
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                        Spacer()
                        if station.isInterchange {
                            Image(systemName: "arrow.triangle.swap")
                                .font(.caption2)
                                .foregroundStyle(DesignSystem.warmAmber)
                        }
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                HStack {
                    Circle().fill(line.color).frame(width: 16, height: 16)
                    Text("\(line.name) \(line.nameZh)")
                        .font(DesignSystem.Typeface.headline)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(line.name)
    }

    // MARK: - Phrases section

    @ViewBuilder
    private var phrasesSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Phrasebook")

            if phraseVM.isLoading {
                LoadingSkeleton(rows: 3)
            } else if let error = phraseVM.errorMessage {
                ErrorRetryView(message: error) {
                    phraseVM.load()
                }
            } else {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    ForEach(phraseVM.categories) { category in
                        NavigationLink {
                            phraseCategoryDetail(category)
                        } label: {
                            HStack {
                                Image(systemName: category.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(DesignSystem.accent)
                                    .frame(width: 28)
                                Text(category.name)
                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                    .foregroundStyle(DesignSystem.textPrimary)
                                Spacer()
                                let count = phraseVM.phrases.filter { $0.category == category.id }.count
                                Text("\(count)")
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
    }

    @ViewBuilder
    private func phraseCategoryDetail(_ category: PhraseCategory) -> some View {
        let phrases = phraseVM.phrases.filter { $0.category == category.id }
        List {
            ForEach(phrases) { phrase in
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(phrase.english)
                            .font(DesignSystem.Typeface.subheadline.weight(.medium))
                            .foregroundStyle(DesignSystem.textPrimary)
                        HStack(spacing: 8) {
                            Text(phrase.chinese)
                                .font(DesignSystem.Typeface.subheadline)
                                .foregroundStyle(DesignSystem.textSecondary)
                            Text(phrase.pinyin)
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                    }
                    Spacer(minLength: 8)
                    Button {
                        phraseVM.speak(phrase)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .foregroundStyle(DesignSystem.accent)
                    .accessibilityLabel("Speak")
                    Button {
                        fullScreenPhrase = phrase
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .foregroundStyle(DesignSystem.textSecondary)
                    .accessibilityLabel("Show full screen")
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(category.name)
        .sheet(item: $fullScreenPhrase) { phrase in
            PhraseFullScreenCard(phrase: phrase) { phraseVM.speak($0) }
        }
    }

    // MARK: - Internet Guide section

    @ViewBuilder
    private var internetSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Internet Guide")
            DesignSystem.packBand("rw-hero-arrival")


            if internetVM.isLoading {
                LoadingSkeleton(rows: 3)
            } else if let error = internetVM.errorMessage {
                ErrorRetryView(message: error) {
                    internetVM.load()
                }
            } else {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    ForEach(internetVM.sections) { section in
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
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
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
        .navigationTitle(section.title)
    }

    // MARK: - Food Guide section

    @ViewBuilder
    private var foodSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Food Guide")
            DesignSystem.packBand("rw-hero-food")


            if foodVM.isLoading {
                LoadingSkeleton(rows: 3)
            } else if let error = foodVM.errorMessage {
                ErrorRetryView(message: error) {
                    foodVM.load()
                }
            } else {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    ForEach(foodVM.sections) { section in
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
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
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
        .navigationTitle(section.title)
    }

    // MARK: - Offline dialing

    /// `tel:` is a system hand-off; in Airplane Mode it fails silently and looks
    /// like a broken button. Intercept before handing off so the traveller knows
    /// why nothing happened. Uses the existing network monitor only — no new
    /// networking or permissions.
    private func dial(_ rawNumber: String) {
        let digits = rawNumber.filter { $0.isNumber }
        guard !digits.isEmpty, let url = URL(string: "tel:\(digits)") else { return }
        guard !network.isOffline else {
            showingOfflineAlert = true
            return
        }
        openURL(url)
    }

    // MARK: - More tools (secondary pages)

    /// Budget, packing and events are planning tools rather than first-hour
    /// survival tasks. They keep their full functionality on their own pushed
    /// pages instead of stretching the Survival tab by three more screens.
    private var moreToolsSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("More tools")

            VStack(alignment: .leading, spacing: 0) {
                toolLink(
                    title: "Budget Calculator",
                    subtitle: "Estimate daily spending in CNY",
                    icon: "yensign.circle.fill",
                    identifier: "survival.tool.budget"
                ) {
                    ScrollView {
                        BudgetCalculatorView()
                            .padding(DesignSystem.Space.lg)
                    }
                    .modernListBackground()
                    .navigationTitle("Budget Calculator")
                    .navigationBarTitleDisplayMode(.inline)
                }

                Divider().overlay(DesignSystem.hairline)

                toolLink(
                    title: "Packing Checklist",
                    subtitle: "Season presets and tick-off list",
                    icon: "checklist",
                    identifier: "survival.tool.packing"
                ) {
                    ScrollView {
                        PackingChecklistView()
                            .padding(DesignSystem.Space.lg)
                    }
                    .modernListBackground()
                    .navigationTitle("Packing Checklist")
                    .navigationBarTitleDisplayMode(.inline)
                }

                Divider().overlay(DesignSystem.hairline)

                toolLink(
                    title: "Events Calendar",
                    subtitle: "Festivals and seasons by month",
                    icon: "calendar.badge.clock",
                    identifier: "survival.tool.events"
                ) {
                    ScrollView {
                        EventsCalendarView()
                            .padding(DesignSystem.Space.lg)
                    }
                    .modernListBackground()
                    .navigationTitle("Events Calendar")
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .padding(.horizontal, DesignSystem.Space.lg)
            .nothingCard()
        }
    }

    private func toolLink<Destination: View>(
        title: String,
        subtitle: String,
        icon: String,
        identifier: String,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: DesignSystem.Space.sm) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DesignSystem.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                        .foregroundStyle(DesignSystem.textPrimary)
                    Text(subtitle)
                        .font(DesignSystem.Typeface.caption2)
                        .foregroundStyle(DesignSystem.textTertiary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
            .frame(minHeight: 44)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Weather section

    @ViewBuilder
    private var weatherSection: some View {
        WeatherGuideView()
    }

    // MARK: - Emergency Contacts section

    @ViewBuilder
    private var emergencyContactsSection: some View {
        EmergencyContactsView()
    }

    // MARK: - Currency Converter section

    @ViewBuilder
    private var currencySection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.packBand("rw-hero-pay")
            CurrencyConverterView()
        }
    }

    // MARK: - Culture Tips section

    @ViewBuilder
    private var cultureSection: some View {
        CultureTipsView()
    }

    // MARK: - Tips section

    @ViewBuilder
    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Survival Tips")

            if viewModel.isLoading && viewModel.tips.isEmpty {
                loadingView
            } else if let error = viewModel.errorMessage, viewModel.tips.isEmpty {
                errorView(error: error)
            } else if viewModel.filteredTips.isEmpty {
                if viewModel.hasSearchText {
                    searchEmptyState
                } else {
                    emptyState
                }
            } else {
                ForEach(viewModel.filteredTips) { tip in
                    tipCard(tip)
                }
            }
        }
    }

    // MARK: - Tip card

    @ViewBuilder
    private func tipCard(_ tip: Tip) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(tip.title)
                    .font(DesignSystem.Typeface.headline)
                    .foregroundStyle(DesignSystem.textPrimary)
                Spacer()
                Button {
                    Haptic.selection()
                    favStore.toggle(FavoriteItem(
                        id: tip.id,
                        type: .tip,
                        title: tip.title,
                        summary: tip.body,
                        dateSaved: Date()
                    ))
                } label: {
                    Image(systemName: favStore.isSaved(tip.id) ? "star.fill" : "star")
                        .font(.body)
                        .foregroundStyle(favStore.isSaved(tip.id) ? DesignSystem.warmAmber : DesignSystem.textTertiary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(favStore.isSaved(tip.id) ? "Remove bookmark" : "Bookmark tip")
                .accessibilityIdentifier("tip.bookmark.\(tip.id)")
                priorityBadge(tip.priority)
            }

            tipBodyWithPhoneLinks(tip.body)

            Label(tip.category.capitalized, systemImage: categoryIcon(tip.category))
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignSystem.Space.lg)
        .nothingCard()
    }

    /// Renders tip body text with tappable phone numbers for emergency calls.
    @ViewBuilder
    private func tipBodyWithPhoneLinks(_ text: String) -> some View {
        let phonePattern = #"\b(12308|12345|12395|12320|110|120|119|122)\b"#
        let regex = try? NSRegularExpression(pattern: phonePattern)
        let nsText = text as NSString
        let matches = regex?.matches(in: text, range: NSRange(location: 0, length: nsText.length)) ?? []

        if matches.isEmpty {
            Text(text)
                .font(DesignSystem.Typeface.subheadline)
                .foregroundStyle(DesignSystem.textSecondary)
        } else {
            VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                Text(text)
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.textSecondary)

                #if os(iOS)
                FlowLayout(spacing: DesignSystem.Space.sm) {
                    phoneChips(matches: matches, nsText: nsText)
                }
                #else
                HStack(spacing: DesignSystem.Space.sm) {
                    phoneChips(matches: matches, nsText: nsText)
                }
                #endif
            }
        }
    }

    @ViewBuilder
    private func phoneChips(matches: [NSTextCheckingResult], nsText: NSString) -> some View {
        ForEach(matches, id: \.range.location) { match in
            let number = nsText.substring(with: match.range)
            let label = emergencyLabel(for: number)
            Button {
                dial(number)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "phone.fill")
                        .font(.caption2)
                    Text("\(label) \(number)")
                        .font(DesignSystem.Typeface.caption.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(DesignSystem.warmRed.opacity(0.12))
                .foregroundStyle(DesignSystem.warmRed)
                .clipShape(Capsule())
            }
            .buttonStyle(PressScaleButtonStyle())
        }
    }

    private func emergencyLabel(for number: String) -> String {
        switch number {
        case "110": return "Police"
        case "120": return "Ambulance"
        case "119": return "Fire"
        case "12395": return "Maritime"
        case "12320": return "Health"
        case "122": return "Traffic"
        case "12308": return "Consular"
        case "12345": return "City"
        default: return "Call"
        }
    }

    private func categoryIcon(_ category: String) -> String {
        switch category.lowercased() {
        case "transport": return "tram.fill"
        case "payment": return "creditcard.fill"
        case "connectivity": return "wifi"
        case "language": return "character.bubble.fill"
        case "safety": return "exclamationmark.shield.fill"
        case "health": return "cross.case.fill"
        case "gear": return "powerplug.fill"
        case "facilities": return "toilet.fill"
        default: return "tag.fill"
        }
    }

    @ViewBuilder
    private func priorityBadge(_ priority: String) -> some View {
        let normalized = priority.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.isEmpty {
            EmptyView()
        } else {
            Text(normalized == "high" ? "High" : "Helpful")
                .font(DesignSystem.Typeface.caption2.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(DesignSystem.surfaceMuted)
                )
                .foregroundStyle(DesignSystem.textTertiary)
        }
    }

    // MARK: - States

    private var loadingView: some View {
        LoadingSkeleton(rows: 3)
            .padding(.vertical, DesignSystem.Space.sm)
    }

    private func errorView(error: String) -> some View {
        ErrorRetryView(message: error, retryTitle: "Show bundled") {
            Task { await viewModel.loadBundled() }
        }
    }

    private var emptyState: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: "shield")
                .font(.largeTitle)
                .foregroundStyle(DesignSystem.textTertiary)
            Text("No survival tips yet")
                .font(DesignSystem.Typeface.headline)
                .foregroundStyle(DesignSystem.textPrimary)
            Text("Guides are bundled in this app.")
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignSystem.Space.xxl)
    }

    private var searchEmptyState: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: "magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(DesignSystem.textTertiary)
            Text("No results")
                .font(DesignSystem.Typeface.headline)
                .foregroundStyle(DesignSystem.textPrimary)
            Text("Try a different search term.")
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignSystem.Space.xxl)
    }

    private func spiceColor(_ level: String) -> Color {
        switch level {
        case "None": return DesignSystem.textTertiary
        case "Mild": return DesignSystem.warmAmber
        case "Medium": return DesignSystem.warmRed
        case "Spicy": return DesignSystem.emergencyRed
        default: return DesignSystem.textSecondary
        }
    }
}


/// Full-screen Chinese phrase card for showing to a driver/waiter.
private struct PhraseFullScreenCard: View {
    let phrase: Phrase
    let onSpeak: (Phrase) -> Void
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .largeTitle) private var phraseChineseSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title2) private var phrasePinyinSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var phraseEnglishSize: CGFloat = 18

    var body: some View {
        ZStack {
            Color(hex: "0F1216").ignoresSafeArea()
            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
                Spacer()
                Text(phrase.chinese)
                    .font(.system(size: phraseChineseSize, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.4)
                    .fixedSize(horizontal: false, vertical: true)
                Text(phrase.pinyin)
                    .font(.system(size: phrasePinyinSize, weight: .regular))
                    .foregroundStyle(.white.opacity(0.65))
                Text(phrase.english)
                    .font(.system(size: phraseEnglishSize, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()
                Button {
                    onSpeak(phrase)
                } label: {
                    Label("Speak", systemImage: "speaker.wave.2.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Capsule().fill(.white))
                        .foregroundStyle(Color(hex: "12161A"))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .padding(24)
        }
    }
}
