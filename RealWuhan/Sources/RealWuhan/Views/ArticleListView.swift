import SwiftUI

@MainActor
final class ArticleListViewModel: ObservableObject {
    @Published var articles: [ArticleSummary] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var searchQuery = ""
    private let repository: ArticleRepository

    init(repository: ArticleRepository = BundledArticleRepository(
        client: .shared,
        cache: .shared
    )) {
        self.repository = repository
    }

    func loadBundled() async {
        articles = (try? await repository.offlineFirstArticles()) ?? []
        errorMessage = nil
    }

    func load() async { await loadBundled() }

    var filteredArticles: [ArticleSummary] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return articles }
        return articles.filter { article in
            article.title.lowercased().contains(query) ||
            article.summary.lowercased().contains(query) ||
            article.tags.contains { $0.lowercased().contains(query) }
        }
    }

    var hasSearchText: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct ArticleListView: View {
    @StateObject private var viewModel = ArticleListViewModel()
    @StateObject private var favStore = FavoritesStore.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DesignSystem.Space.md) {
                    if viewModel.isLoading && viewModel.articles.isEmpty {
                        loadingView
                    } else if let error = viewModel.errorMessage, viewModel.articles.isEmpty {
                        errorView(error: error)
                    } else if viewModel.filteredArticles.isEmpty {
                        if viewModel.hasSearchText {
                            searchEmptyState
                        } else {
                            emptyState
                        }
                    } else {
                        ForEach(viewModel.filteredArticles) { article in
                            NavigationLink {
                                ArticleDetailView(article: article)
                            } label: {
                                articleCard(article)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("articleCard")
                        }
                    }
                }
                .padding(.horizontal, DesignSystem.Space.lg)
                .padding(.top, DesignSystem.Space.sm)
                .padding(.bottom, DesignSystem.Space.xxl + 56)
            }
            .modernListBackground()
            #if os(iOS)
            .searchable(text: $viewModel.searchQuery, placement: .navigationBarDrawer, prompt: "Search stories")
            #else
            .searchable(text: $viewModel.searchQuery, prompt: "Search stories")
            #endif
            .task { await viewModel.load() }
        }
    }

    // MARK: - Article card

    @ViewBuilder
    private func articleCard(_ article: ArticleSummary) -> some View {
        HStack(alignment: .top, spacing: DesignSystem.Space.md) {
            if let cover = article.images?.first {
                BundledArticleImage(path: cover.src, alt: cover.alt)
                    .frame(width: 92, height: 92)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous))
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                HStack(alignment: .firstTextBaseline) {
                    Text(article.title)
                        .font(DesignSystem.Typeface.headline)
                        .foregroundStyle(DesignSystem.textPrimary)
                        .lineLimit(2)
                        // 320pt 的 SE 上缩略图 + 两级 24pt 边距只给正文留七十来点，
                        // 先收紧字距、再让标题在 HStack 里优先占宽，否则整行被裁成半句。
                        .allowsTightening(true)
                        .minimumScaleFactor(0.85)
                        .layoutPriority(1)
                    Spacer(minLength: 0)
                    Button {
                        favStore.toggle(FavoriteItem(
                            id: article.id,
                            type: .article,
                            title: article.title,
                            summary: article.summary,
                            dateSaved: Date()
                        ))
                    } label: {
                        Image(systemName: favStore.isSaved(article.id) ? "star.fill" : "star")
                            .font(.body)
                            .foregroundStyle(favStore.isSaved(article.id) ? DesignSystem.warmAmber : DesignSystem.textTertiary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(favStore.isSaved(article.id) ? "Remove bookmark" : "Bookmark story")
                }

                Text(article.summary)
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)
                    .lineLimit(2)
                    .allowsTightening(true)

                HStack(spacing: DesignSystem.Space.sm) {
                    if let firstTag = article.tags.first {
                        Text(firstTag)
                            .font(DesignSystem.Typeface.caption2.weight(.medium))
                            .foregroundStyle(DesignSystem.textTertiary)
                    }
                    Spacer()
                    Text(FormattingHelpers.shortDateString(from: article.publishedAt))
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textTertiary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignSystem.Space.lg)
        .nothingCard()
    }

    // MARK: - States

    private var loadingView: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            ProgressView()
                .tint(DesignSystem.accent)
            Text("Loading stories…")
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
            Image(systemName: "book")
                .font(.largeTitle)
                .foregroundStyle(DesignSystem.textTertiary)
            Text("No stories yet")
                .font(DesignSystem.Typeface.headline)
                .foregroundStyle(DesignSystem.textPrimary)
            Text("Stories are bundled in this app.")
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
}
