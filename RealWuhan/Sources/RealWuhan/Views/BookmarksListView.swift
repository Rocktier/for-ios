import SwiftUI

struct BookmarksListView: View {
    @StateObject private var favStore = FavoritesStore.shared
    @StateObject private var favVM = FavoritesViewModel()

    var body: some View {
        List {
            if !favVM.savedArticles.isEmpty {
                Section("Articles") {
                    ForEach(favVM.savedArticles) { item in
                        row(for: item, icon: "book")
                    }
                }
            }

            if !favVM.savedPlaces.isEmpty {
                Section("Places") {
                    ForEach(favVM.savedPlaces) { item in
                        row(for: item, icon: "mappin")
                    }
                }
            }

            if !favVM.savedTips.isEmpty {
                Section("Tips") {
                    ForEach(favVM.savedTips) { item in
                        row(for: item, icon: "lightbulb")
                    }
                }
            }

            if favStore.isEmpty {
                ContentUnavailableView(
                    "No Bookmarks",
                    systemImage: "star",
                    description: Text("Tap the star icon on articles, places, or tips to save them here.")
                )
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        .modernListBackground()
        #endif
        .navigationTitle("Bookmarks")
        .onAppear { favVM.load() }
        .onChange(of: favStore.items.count) { _, _ in favVM.load() }
    }

    /// A saved item only stores its title, so resolve it back to the bundled
    /// record before pushing the detail screen.
    @ViewBuilder
    private func row(for item: FavoriteItem, icon: String) -> some View {
        if let article = favVM.article(for: item) {
            NavigationLink {
                ArticleDetailView(article: article)
            } label: {
                label(item, icon: icon)
            }
            .swipeActions {
                removeButton(item)
            }
        } else if let place = favVM.place(for: item) {
            NavigationLink {
                PlaceDetailView(place: place)
            } label: {
                label(item, icon: icon)
            }
            .swipeActions {
                removeButton(item)
            }
        } else if let tip = favVM.tip(for: item) {
            NavigationLink {
                TipDetailView(tip: tip)
            } label: {
                label(item, icon: icon)
            }
            .swipeActions {
                removeButton(item)
            }
        } else {
            label(item, icon: icon)
                .swipeActions {
                    removeButton(item)
                }
        }
    }

    private func label(_ item: FavoriteItem, icon: String) -> some View {
        HStack(spacing: DesignSystem.Space.sm) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(DesignSystem.textTertiary)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                    .foregroundStyle(DesignSystem.textPrimary)
                Text(item.summary)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .lineLimit(1)
            }
        }
    }

    private func removeButton(_ item: FavoriteItem) -> some View {
        Button(role: .destructive) {
            favStore.remove(item.id)
            favVM.load()
        } label: {
            Label("Remove", systemImage: "trash")
        }
    }
}
