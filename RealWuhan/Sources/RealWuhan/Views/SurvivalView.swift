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
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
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
                            budgetSection
                            weatherSection.id("weather")
                            emergencyContactsSection.id("emergency")
                            currencySection.id("currency")
                            packingSection
                            eventsSection
                            cultureSection
                            tipsSection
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
        }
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

        // Emergency contacts: name / phone / address. "Hospital" must surface.
        let emergencyHits = EmergencyContacts.filter { contact in
            contact.name.lowercased().contains(query) ||
                contact.address.lowercased().contains(query) ||
                contact.phone.contains(query)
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
                                .buttonStyle(.plain)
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
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            Label(contact.name, systemImage: contact.icon)
                .font(DesignSystem.Typeface.title2)
            Text(contact.address)
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textSecondary)
            // 强解包的 tel: URL 在 phone 没有数字时直接崩（URL(string: "tel:") == nil）。
            // 号码一律走 EmergencyContact.dialURL，取不到就把这一行降级成纯文本。
            if let dial = contact.dialURL {
                Link(destination: dial) {
                    Label(contact.phone, systemImage: "phone.fill")
                }
                .tint(DesignSystem.accent)
            } else {
                Label("No dialable number", systemImage: "phone.circle")
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
        }
        .padding(DesignSystem.Space.lg)
        .navigationTitle(contact.name)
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
                scenarioTile("Pay & Money", icon: "creditcard", anchor: "currency", proxy: proxy)
                scenarioTile("Metro & Taxi", icon: "tram.fill", anchor: "metro", proxy: proxy)
                scenarioTile("Emergency & SOS", icon: "sos", anchor: "emergency", proxy: proxy)
            }
        }
    }

    private func scenarioTile(
        _ title: String,
        icon: String,
        anchor: String,
        proxy: ScrollViewProxy
    ) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                proxy.scrollTo(anchor, anchor: .top)
            }
        } label: {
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
        .buttonStyle(.plain)
        .accessibilityHint("Jumps to this section")
    }

    // MARK: - Metro section

    @ViewBuilder
    private var metroSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Transport")
            DesignSystem.packBand("rw-hero-transport")


            if metroVM.isLoading {
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading metro…")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.vertical, DesignSystem.Space.sm)
            } else if let error = metroVM.errorMessage {
                Text(error)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.warmRed)
                    .padding(.vertical, DesignSystem.Space.sm)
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
                        .buttonStyle(.plain)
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
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading phrases…")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.vertical, DesignSystem.Space.sm)
            } else if let error = phraseVM.errorMessage {
                Text(error)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.warmRed)
                    .padding(.vertical, DesignSystem.Space.sm)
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
                        .buttonStyle(.plain)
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
                    .buttonStyle(.plain)
                    .foregroundStyle(DesignSystem.accent)
                    .accessibilityLabel("Speak")
                    Button {
                        fullScreenPhrase = phrase
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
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
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading guide…")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.vertical, DesignSystem.Space.sm)
            } else if let error = internetVM.errorMessage {
                Text(error)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.warmRed)
                    .padding(.vertical, DesignSystem.Space.sm)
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
                        .buttonStyle(.plain)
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
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading food guide…")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.vertical, DesignSystem.Space.sm)
            } else if let error = foodVM.errorMessage {
                Text(error)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.warmRed)
                    .padding(.vertical, DesignSystem.Space.sm)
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
                        .buttonStyle(.plain)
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

    // MARK: - Budget section

    @ViewBuilder
    private var budgetSection: some View {
        BudgetCalculatorView()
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

    // MARK: - Packing Checklist section

    @ViewBuilder
    private var packingSection: some View {
        PackingChecklistView()
    }

    // MARK: - Events Calendar section

    @ViewBuilder
    private var eventsSection: some View {
        EventsCalendarView()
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
                    favStore.toggle(FavoriteItem(
                        id: tip.id,
                        type: .tip,
                        title: tip.title,
                        summary: tip.body,
                        dateSaved: Date()
                    ))
                } label: {
                    Image(systemName: favStore.isSaved(tip.id) ? "star.fill" : "star")
                        .font(.caption)
                        .foregroundStyle(favStore.isSaved(tip.id) ? DesignSystem.warmAmber : DesignSystem.textTertiary)
                }
                .buttonStyle(.plain)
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

                HStack(spacing: DesignSystem.Space.sm) {
                    ForEach(matches, id: \.range.location) { match in
                        let number = nsText.substring(with: match.range)
                        let label = emergencyLabel(for: number)
                        Button {
                            if let url = URL(string: "tel:\(number)") {
                                openURL(url)
                            }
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
                        .buttonStyle(.plain)
                    }
                }
            }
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
        VStack(spacing: DesignSystem.Space.sm) {
            ProgressView()
                .tint(DesignSystem.accent)
            Text("Loading survival tips…")
                .font(DesignSystem.Typeface.subheadline)
                .foregroundStyle(DesignSystem.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignSystem.Space.xxl)
    }

    private func errorView(error: String) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            HStack(spacing: DesignSystem.Space.xs) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(DesignSystem.warmRed)
                Text(error)
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.warmRed)
            }
            Button("Show bundled") {
                Task { await viewModel.loadBundled() }
            }
            .font(DesignSystem.Typeface.subheadline.weight(.medium))
            .tint(DesignSystem.textTertiary)
        }
        .padding(DesignSystem.Space.lg)
        .nothingCard()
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
        case "None": return .gray
        case "Mild": return DesignSystem.warmAmber
        case "Medium": return DesignSystem.warmRed
        case "Spicy": return .red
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
            Color.black.ignoresSafeArea()
            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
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
                        .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
            }
            .padding(24)
        }
    }
}
