import SwiftUI
import MapKit

@MainActor
final class PlacesViewModel: ObservableObject {
    @Published var places: [Place] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var searchQuery = ""
    @Published var selectedCategory: String?
    private let repository: PlaceRepository

    init(repository: PlaceRepository = BundledPlaceRepository(
        client: .shared,
        cache: .shared
    )) {
        self.repository = repository
    }

    /// Raw machine categories; display names come from `PlaceCategory` so the
    /// filter still matches `food-street` while the chip reads "Food Streets".
    var categories: [String] {
        Array(Set(places.map(\.category))).sorted { a, b in
            PlaceCategory.displayName(a) < PlaceCategory.displayName(b)
        }
    }

    var filteredPlaces: [Place] {
        var result = places
        if let cat = selectedCategory {
            result = result.filter { $0.category == cat }
        }
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return result }
        return result.filter { place in
            place.name.lowercased().contains(query) ||
            place.address.lowercased().contains(query) ||
            place.district.lowercased().contains(query) ||
            place.tags.contains { $0.lowercased().contains(query) } ||
            place.category.lowercased().contains(query)
        }
    }

    var hasSearchText: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func loadBundled() async {
        places = (try? await repository.offlineFirstPlaces()) ?? []
        errorMessage = nil
    }

    func load() async { await loadBundled() }
}

struct PlacesView: View {
    @StateObject private var viewModel = PlacesViewModel()
    @State private var selectedPlace: Place?
    @State private var mapFocus: Place?
    @State private var carouselSelection: String?
    @State private var showMap = PlacesView.initialMapState
    @State private var sortByNearest = false
    @State private var recenterRequest: UUID?
    @StateObject private var favStore = FavoritesStore.shared
    @StateObject private var locationService = LocationService.shared
    @StateObject private var coverResolver = PlaceCoverResolver.shared
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title3) private var recenterIconSize: CGFloat = 18

    /// Debug-only screenshot hook. Compiled out of the App Store build.
    private static var initialMapState: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-UITestMap")
        #else
        false
        #endif
    }

    private var sortedPlaces: [Place] {
        let filtered = viewModel.filteredPlaces
        guard sortByNearest, let userLoc = locationService.userLocation else { return filtered }
        return filtered.sorted { a, b in
            guard let ca = a.coordinate, let cb = b.coordinate else { return false }
            let locA = CLLocation(latitude: ca.latitude, longitude: ca.longitude)
            let locB = CLLocation(latitude: cb.latitude, longitude: cb.longitude)
            return userLoc.distance(from: locA) < userLoc.distance(from: locB)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if showMap {
                    placesMap
                } else {
                    placesList
                }
            }
            .modernListBackground()
            #if os(iOS)
            // 目的地必须挂在栈的内容上、整栈注册一次。原先它跟着 `placeCard` 每个卡片各注册
            // 一份、40 个注册共享同一个 `selectedPlace`：按钮 action 照跑（所以看得到按下动画），
            // push 请求却不归当前栈认领，被静默丢弃。挂到 Group 上还顺带修好地图轮播那条
            // 从未注册过目的地的路径。
            .navigationDestination(item: $selectedPlace) { PlaceDetailView(place: $0) }
            #endif
            #if os(iOS)
            .searchable(text: $viewModel.searchQuery, placement: .navigationBarDrawer, prompt: "Search places")
            #else
            .searchable(text: $viewModel.searchQuery, prompt: "Search places")
            #endif
            .task { await viewModel.load() }
            .task { await coverResolver.loadIfNeeded() }
            .onAppear {
                #if DEBUG
                // Debug screenshot runs must not be covered by a system alert.
                guard !ProcessInfo.processInfo.arguments.contains("-UITestSkipLocationPrompt") else { return }
                #endif
                locationService.requestPermission()
            }
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showMap.toggle()
                    } label: {
                        Image(systemName: showMap ? "list.bullet" : "map")
                    }
                    .tint(DesignSystem.accent)
                    .accessibilityLabel(showMap ? "Show list" : "Show map")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            sortByNearest = false
                        } label: {
                            Label("Default order", systemImage: sortByNearest ? "circle" : "checkmark.circle.fill")
                        }
                        Button {
                            sortByNearest = true
                            locationService.requestOneShotFix()
                        } label: {
                            Label("Nearest first", systemImage: sortByNearest ? "checkmark.circle.fill" : "circle")
                        }
                        .disabled(locationService.authorizationStatus == .denied)
                    } label: {
                        Image(systemName: sortByNearest ? "location.circle.fill" : "location.circle")
                    }
                    .tint(DesignSystem.accent)
                    .accessibilityLabel("Sort places")
                }
                #endif
            }
        }
    }

    // MARK: - Map

    private var placesMap: some View {
        ZStack(alignment: .bottomTrailing) {
            WuhanOfflineMapView(
                places: viewModel.filteredPlaces,
                focus: mapFocus,
                userLocation: locationService.userLocation,
                recenterRequest: recenterRequest
            ) { place in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { mapFocus = place }
                carouselSelection = place.id
            }

            if let focus = mapFocus {
                VStack(spacing: 8) {
                    HStack {
                        Text(focus.name)
                            .font(DesignSystem.Typeface.caption.weight(.semibold))
                            .foregroundStyle(DesignSystem.textPrimary)
                        Spacer()
                        Button {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                                mapFocus = nil
                                carouselSelection = nil
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close map cards")
                    }
                    .padding(.horizontal, 12)

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 10) {
                            ForEach(viewModel.filteredPlaces) { place in
                                Button {
                                    selectedPlace = place
                                } label: {
                                    HStack(spacing: 10) {
                                        // 地图底下这一排是用户决定「先进哪个」的地方，
                                        // 之前只有两行字。缩略图走详情页同一套封面解析，
                                        // 解析不到才落区域底图。
                                        Group {
                                            if let cover = coverResolver.coverPath(for: place) {
                                                BundledArticleImage(path: cover)
                                            } else {
                                                PlaceCoverFallback(district: place.district, category: place.category)
                                            }
                                        }
                                        .frame(width: 58, height: 58)
                                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous))

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(place.name)
                                                .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                                                .foregroundStyle(DesignSystem.textPrimary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                            Text("\(PlaceCategory.displayName(place.category)) · \(place.district)")
                                                .font(DesignSystem.Typeface.caption2)
                                                .foregroundStyle(DesignSystem.textSecondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .frame(width: 220, alignment: .leading)
                                    .padding(12)
                                    .background(
                                        RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                                            .fill(DesignSystem.surface)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                                            .stroke(place.id == focus.id ? DesignSystem.accent : DesignSystem.hairline,
                                                    lineWidth: place.id == focus.id ? 1.5 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .id(place.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $carouselSelection)
                    .frame(height: 88)
                    .onChange(of: carouselSelection) { _, newValue in
                        guard let newValue,
                              let place = viewModel.filteredPlaces.first(where: { $0.id == newValue }),
                              place.id != mapFocus?.id
                        else { return }
                        Haptic.selection()
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { mapFocus = place }
                    }
                }
                .padding(.bottom, 8)
            }

            Button {
                if locationService.userLocation != nil {
                    recenterRequest = UUID()
                } else {
                    locationService.requestOneShotFix()
                }
            } label: {
                Image(systemName: "location.fill")
                    .font(.system(size: recenterIconSize, weight: .semibold))
                    .foregroundStyle(DesignSystem.accent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(DesignSystem.surface))
                    .overlay(Circle().stroke(DesignSystem.hairline, lineWidth: 1))
                    .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            .padding(.trailing, DesignSystem.Space.md)
            .padding(.bottom, mapFocus == nil ? DesignSystem.Space.md : 116)
            .accessibilityLabel("Recenter on my location")
        }

    }

    private var placesList: some View {
        ScrollView {
            VStack(spacing: DesignSystem.Space.md) {
                if !viewModel.categories.isEmpty {
                    categoryFilter
                }

                if viewModel.isLoading && viewModel.places.isEmpty {
                    loadingView
                } else if let error = viewModel.errorMessage, viewModel.places.isEmpty {
                    errorView(error: error)
                } else if sortedPlaces.isEmpty {
                    if viewModel.hasSearchText || viewModel.selectedCategory != nil {
                        searchEmptyState
                    } else {
                        emptyState
                    }
                } else {
                    ForEach(sortedPlaces) { place in
                        placeCard(place)
                    }
                }
            }
            .padding(.horizontal, DesignSystem.Space.lg)
            .padding(.top, DesignSystem.Space.sm)
            .padding(.bottom, DesignSystem.Space.xxl + 56)
        }
    }

    // MARK: - Category filter

    private var categoryFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DesignSystem.Space.sm) {
                categoryChip(title: "All", isSelected: viewModel.selectedCategory == nil && !sortByNearest) {
                    viewModel.selectedCategory = nil
                    sortByNearest = false
                }
                if locationService.isAuthorized {
                    categoryChip(title: "Nearest", isSelected: sortByNearest) {
                        sortByNearest = true
                        viewModel.selectedCategory = nil
                    }
                }
                ForEach(viewModel.categories, id: \.self) { category in
                    categoryChip(title: PlaceCategory.displayName(category), isSelected: viewModel.selectedCategory == category && !sortByNearest) {
                        viewModel.selectedCategory = category
                        sortByNearest = false
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DesignSystem.Typeface.caption.weight(.semibold))
                .dsChip(selected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    // MARK: - Place card

    @ViewBuilder
    private func placeCard(_ place: Place) -> some View {
        Button {
            selectedPlace = place
        } label: {
            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                if let cover = coverResolver.coverPath(for: place) {
                    BundledArticleImage(path: cover)
                        .frame(height: 120)
                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous))
                } else {
                    PlaceCoverFallback(district: place.district, category: place.category)
                        .frame(height: 120)
                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous))
                }
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(place.name)
                            .font(DesignSystem.Typeface.headline)
                            .foregroundStyle(DesignSystem.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let nameZh = place.nameZh, !nameZh.isEmpty {
                            Text(nameZh)
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                    }
                    Spacer(minLength: DesignSystem.Space.sm)
                    Button {
                        favStore.toggle(FavoriteItem(
                            id: place.id,
                            type: .place,
                            title: place.name,
                            summary: "\(PlaceCategory.displayName(place.category)) · \(place.district)",
                            dateSaved: Date()
                        ))
                    } label: {
                        Image(systemName: favStore.isSaved(place.id) ? "star.fill" : "star")
                            .font(.body)
                            .foregroundStyle(favStore.isSaved(place.id) ? DesignSystem.warmAmber : DesignSystem.textTertiary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                HStack(alignment: .firstTextBaseline, spacing: DesignSystem.Space.xs) {
                    Text("\(PlaceCategory.displayName(place.category)) · \(place.district)")
                        .font(DesignSystem.Typeface.caption.weight(.medium))
                        .foregroundStyle(DesignSystem.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let dist = distanceString(for: place) {
                        Text(dist)
                            .font(DesignSystem.Typeface.caption2.weight(.medium))
                            .foregroundStyle(DesignSystem.textTertiary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(DesignSystem.surfaceMuted))
                    }
                }

                if let tip = place.localTips, !tip.isEmpty {
                    Text(tip)
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textTertiary)
                        .lineLimit(1)
                } else if place.englishFriendly == true {
                    Label("English OK", systemImage: "checkmark.seal.fill")
                        .font(DesignSystem.Typeface.caption2.weight(.semibold))
                        .foregroundStyle(DesignSystem.river)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DesignSystem.Space.lg)
            .nothingCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("placeCard")
    }

    /// Compact badges for the list card. The full-size version lives in
    /// PlaceDetailView.
    @ViewBuilder
    private func paymentBadges(_ methods: [String]) -> some View {
        #if os(iOS)
        FlowLayout(spacing: DesignSystem.Space.xs) {
            ForEach(methods, id: \.self) { method in
                Text(method)
                    .font(DesignSystem.Typeface.caption2.weight(.medium))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(DesignSystem.surfaceMuted))
                    .foregroundStyle(DesignSystem.textSecondary)
            }
        }
        #else
        HStack(spacing: DesignSystem.Space.xs) {
            ForEach(methods, id: \.self) { method in
                Text(method)
                    .font(DesignSystem.Typeface.caption2.weight(.medium))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(DesignSystem.surfaceMuted))
                    .foregroundStyle(DesignSystem.textSecondary)
            }
        }
        #endif
    }

    private func distanceString(for place: Place) -> String? {
        guard let distance = locationService.distance(to: place) else { return nil }
        return UnitFormatter.distance(meters: distance)
    }

    // MARK: - States

    private var loadingView: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            ProgressView()
                .tint(DesignSystem.accent)
            Text("Loading places…")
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
            Image(systemName: "map")
                .font(.largeTitle)
                .foregroundStyle(DesignSystem.textTertiary)
            Text("No places available")
                .font(DesignSystem.Typeface.headline)
                .foregroundStyle(DesignSystem.textPrimary)
            Text("Places are bundled in this app.")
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
            Text("Try a different search term or category.")
                .font(DesignSystem.Typeface.body)
                .foregroundStyle(DesignSystem.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignSystem.Space.xxl)
    }
}
#if os(iOS)
struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var x: CGFloat = bounds.minX
        var y: CGFloat = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.minX + maxWidth {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
#endif
