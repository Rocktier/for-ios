import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Place detail, extracted so search results and the Plan tab can push the same
/// screen instead of duplicating the layout.
struct PlaceDetailView: View {
    let place: Place
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var network = NetworkStatus.shared
    @StateObject private var tripVM = TripViewModel()
    @StateObject private var coverResolver = PlaceCoverResolver.shared
    @StateObject private var passport = PassportStore.shared
    @StateObject private var favStore = FavoritesStore.shared
    @State private var showingTaxiCard = false
    @State private var addedTripName: String?
    @State private var confirmationTask: Task<Void, Never>?
    @State private var showingMap = false
    @State private var showingStampSeal = false
    @State private var copiedAddress = false
    @State private var sheet: PlaceDetailSheet?

    /// One `@State` for both sheets: SwiftUI does not support two `.sheet`
    /// registrations on the same view, and the share sheet used to steal the
    /// Add-to-Trip presentation.
    enum PlaceDetailSheet: Identifiable {
        case share(UIImage)
        case addToTrip

        var id: String {
            switch self {
            case .share: return "share"
            case .addToTrip: return "addToTrip"
            }
        }
    }

    private var chineseName: String {
        place.nameZh?.isEmpty == false ? place.nameZh! : place.name
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Space.lg) {
                if let cover = coverResolver.coverPath(for: place) {
                    BundledArticleImage(path: cover)
                        .frame(height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                }
                Text(PlaceCategory.displayName(place.category))
                    .font(DesignSystem.Typeface.overline)
                    .tracking(1.2)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .padding(.top, DesignSystem.Space.xs)

                Text(place.name)
                    .font(DesignSystem.Typeface.title2)
                    .foregroundStyle(DesignSystem.textPrimary)

                if let nameZh = place.nameZh, !nameZh.isEmpty {
                    Text(nameZh)
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textTertiary)
                }

                actionPanel

                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    Label(place.address, systemImage: "mappin.circle.fill")
                        .foregroundStyle(DesignSystem.textSecondary)
                    if let hours = place.hours, !hours.isEmpty {
                        Label(hours, systemImage: "clock")
                            .foregroundStyle(DesignSystem.textSecondary)
                    }
                    if let ticket = place.ticket, !ticket.isEmpty {
                        Label(ticket, systemImage: "ticket")
                            .foregroundStyle(DesignSystem.textSecondary)
                    }
                    if let metro = place.metro, !metro.isEmpty {
                        Label(metro, systemImage: "tram.fill")
                            .foregroundStyle(DesignSystem.textSecondary)
                    }
                    if let timeNeeded = place.timeNeeded, !timeNeeded.isEmpty {
                        Label(timeNeeded, systemImage: "timer")
                            .foregroundStyle(DesignSystem.textSecondary)
                    }
                }
                .font(DesignSystem.Typeface.body)

                if !place.paymentMethods.isEmpty {
                    VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                        Text("Payment")
                            .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                            .foregroundStyle(DesignSystem.textPrimary)
                        paymentBadges(place.paymentMethods)
                    }
                } else if let ticket = place.ticket, ticket.localizedCaseInsensitiveContains("free") {
                    // Free parks, museums and campuses have no payment step at
                    // all; inventing "Cash / Card" here would be made up data.
                    Label("Free entry, no payment needed", systemImage: "ticket")
                        .font(DesignSystem.Typeface.caption.weight(.medium))
                        .foregroundStyle(DesignSystem.river)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(DesignSystem.riverSoft))
                }

                if let tip = place.localTips, !tip.isEmpty {
                    VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                        Label("Local tip", systemImage: "lightbulb.fill")
                            .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                            .foregroundStyle(DesignSystem.textTertiary)
                        Text(tip)
                            .font(DesignSystem.Typeface.body)
                            .foregroundStyle(DesignSystem.textSecondary)
                    }
                    .padding(DesignSystem.Space.lg)
                    .nothingCard()
                }

                Button {
                    openMaps(for: place)
                } label: {
                    Label("Open in Apple Maps", systemImage: "map")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(PressScaleButtonStyle())
                .tint(DesignSystem.textTertiary)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous)
                        .fill(DesignSystem.surfaceMuted)
                )
            }
            .padding(.horizontal, DesignSystem.Space.lg)
            .padding(.bottom, DesignSystem.Space.xxl)
        }
        .modernListBackground()
        .overlay {
            if showingStampSeal {
                StampSealView(text: chineseName, region: place.wuhanRegion, diameter: 168)
                    .transition(.scale(scale: 1.9).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .top) {
            if let addedTripName {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DesignSystem.warmGreen)
                    Text("Added to \(addedTripName)")
                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                        .foregroundStyle(DesignSystem.textPrimary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Capsule().fill(DesignSystem.surface))
                .overlay(Capsule().stroke(DesignSystem.hairline, lineWidth: 0.5))
                .padding(.horizontal, DesignSystem.Space.lg)
                .padding(.top, DesignSystem.Space.xs)
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityIdentifier("place.addedConfirmation")
            }
        }
        .navigationTitle(place.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptic.selection()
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
                        .foregroundStyle(favStore.isSaved(place.id) ? DesignSystem.warmAmber : DesignSystem.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(favStore.isSaved(place.id) ? "Remove bookmark" : "Bookmark place")
                .accessibilityIdentifier("place.favorite")
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        render(PlacePostcardCard(
                            place: place,
                            coverPath: coverResolver.coverPath(for: place),
                            isVisited: passport.isVisited(place.id),
                            stampDate: passport.stampDate(for: place.id)
                        ))
                    } label: {
                        Label("Postcard — cover, coordinates, Wuhan fact", systemImage: "photo.on.rectangle.angled")
                    }
                    Button {
                        render(PlaceShareCard(place: place))
                    } label: {
                        Label("Editorial card", systemImage: "rectangle.portrait")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(Text("Share place card"))
                .accessibilityIdentifier("place.share")
            }
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .share(let image):
                ActivityShareSheet(items: [image])
            case .addToTrip:
                AddToTripSheet(place: place, viewModel: tripVM) { tripName in
                    showAddedConfirmation(tripName)
                }
            }
        }
        .task { tripVM.loadTrips() }
        .task { await coverResolver.loadIfNeeded() }
        .fullScreenCover(isPresented: $showingTaxiCard) {
            TaxiCardView(place: place)
        }
        .navigationDestination(isPresented: $showingMap) {
            PlaceOnOfflineMapView(place: place)
        }
    }

    private func showAddedConfirmation(_ tripName: String) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84)) {
            addedTripName = tripName
        }
        confirmationTask?.cancel()
        confirmationTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                addedTripName = nil
            }
        }
    }

    @MainActor
    private func render<T: View>(_ content: T) {
        let renderer = ImageRenderer(
            content: content
                .environment(\.colorScheme, .light)
        )
        renderer.scale = 3
        if let image = renderer.uiImage {
            sheet = .share(image)
        }
    }

    // MARK: - On-the-ground actions

    /// The three things a traveller needs while standing on the pavement:
    /// show the name to a driver, paste the address into a ride-hailing app,
    /// and put the place into today's plan.
    private var actionPanel: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            Button {
                showingTaxiCard = true
            } label: {
                Label("Show to driver", systemImage: "car.fill")
                    .font(DesignSystem.Typeface.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous)
                            .fill(DesignSystem.accent)
                    )
                    .foregroundStyle(DesignSystem.textOnAccent)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityIdentifier("place.showToDriver")
            .accessibilityHint("Opens a full-screen card with the Chinese name and address")

            HStack(spacing: DesignSystem.Space.sm) {
                actionButton(
                    title: copiedAddress ? "Copied" : "Copy address",
                    icon: copiedAddress ? "checkmark" : "doc.on.doc",
                    testId: "place.copyAddress"
                ) {
                    copyAddress()
                }
                actionButton(title: "Add to Trip", icon: "calendar.badge.plus", testId: "place.addToTrip") {
                    sheet = .addToTrip
                }
                actionButton(title: "Offline map", icon: "map", testId: "place.offlineMap") {
                    showingMap = true
                }
            }

            stampButton
        }
        .padding(DesignSystem.Space.md)
        .nothingCard()
    }

    /// "Visited / Stamp": records the visit locally for the Wuhan Passport.
    private var stampButton: some View {
        let visited = passport.isVisited(place.id)
        return Button {
            toggleVisited()
        } label: {
            HStack(spacing: DesignSystem.Space.xs) {
                Image(systemName: visited ? "checkmark.seal.fill" : "seal")
                    .font(.body.weight(.semibold))
                Text(visited ? "Visited · Stamped" : "Visited / Stamp")
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                if visited, let date = passport.stampDate(for: place.id) {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(DesignSystem.Typeface.caption)
                        .opacity(0.85)
                }
            }
            .padding(.horizontal, DesignSystem.Space.md)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                    .fill(visited ? DesignSystem.accent : DesignSystem.accentLight)
            )
            .foregroundStyle(visited ? DesignSystem.textOnAccent : DesignSystem.accent)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier("place.stamp")
        .accessibilityLabel(visited ? "Visited, stamped. Tap to remove stamp" : "Mark visited and stamp your Wuhan Passport")
    }

    private func toggleVisited() {
        if passport.isVisited(place.id) {
            passport.removeVisited(place.id)
            Haptic.selection()
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { showingStampSeal = false }
            return
        }
        passport.markVisited(place.id)
        // 先用 heavy 模拟实木印章落纸撞击，紧接 success 确认，手感更真实。
        Haptic.impact(.heavy)
        Haptic.success()
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.62)) {
            showingStampSeal = true
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { showingStampSeal = false }
        }
    }

    private func actionButton(title: String, icon: String, testId: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.body.weight(.medium))
                Text(title)
                    .font(DesignSystem.Typeface.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DesignSystem.Space.sm)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                    .fill(DesignSystem.surfaceMuted)
            )
            .foregroundStyle(DesignSystem.textSecondary)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier(testId)
    }

    /// Paste-ready Chinese for DiDi / Amap: name on the first line, full
    /// address on the second. Matches TaxiCardView so either entry point
    /// produces the same clipboard content.
    private func copyAddress() {
        let text = place.address.isEmpty ? chineseName : "\(chineseName)\n\(place.address)"
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84)) { copiedAddress = true }
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84)) { copiedAddress = false }
        }
    }

    @ViewBuilder
    private func paymentBadges(_ methods: [String]) -> some View {
        #if os(iOS)
        FlowLayout(spacing: DesignSystem.Space.xs) {
            ForEach(methods, id: \.self) { method in
                badge(method)
            }
        }
        #else
        HStack(spacing: DesignSystem.Space.xs) {
            ForEach(methods, id: \.self) { method in
                badge(method)
            }
        }
        #endif
    }

    private func badge(_ method: String) -> some View {
        Text(method)
            .font(DesignSystem.Typeface.caption2.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(DesignSystem.surfaceMuted)
            )
            .foregroundStyle(DesignSystem.textSecondary)
    }

    /// Uses coordinates when available (more reliable inside China), falls back
    /// to a name search.
    private func openMaps(for place: Place) {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"

        var queryItems: [URLQueryItem] = []
        if let coord = place.coordinate {
            queryItems.append(URLQueryItem(name: "ll", value: "\(coord.latitude),\(coord.longitude)"))
        }
        if let encoded = place.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            queryItems.append(URLQueryItem(name: "q", value: encoded))
        }
        components.queryItems = queryItems

        if let url = components.url {
            if network.isOffline {
                showingMap = true
            } else {
                openURL(url)
            }
        }
    }
}

/// One-place offline map. Pushed from the detail screen so "Offline map" never
/// hands the traveller off to a network map.
struct PlaceOnOfflineMapView: View {
    let place: Place

    var body: some View {
        WuhanOfflineMapView(places: [place], focus: place) { _ in }
            .navigationTitle(place.name)
            .navigationBarTitleDisplayMode(.inline)
    }
}
