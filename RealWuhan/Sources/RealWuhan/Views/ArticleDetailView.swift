import SwiftUI

@MainActor
final class ArticleDetailViewModel: ObservableObject {
    @Published var article: Article?
    @Published var isLoading = false
    @Published var errorMessage: String?
    private let repository: ArticleRepository

    init(repository: ArticleRepository = BundledArticleRepository(
        client: .shared,
        cache: .shared
    )) {
        self.repository = repository
    }

    /// 列表 wrapper 只有 summary 字段，`bodyBlocks` 是空的（4,653 个正文块全在
    /// `articles/<slug>.json` 里）。这里原先是把 summary 原样赋给自己：
    /// 离线打开一篇故事永远只有摘要，包里的正文一次都没被读到过。
    func load(article summary: ArticleSummary) async {
        isLoading = true
        defer { isLoading = false }
        article = (try? await repository.fetchArticleDetail(slug: summary.slug)) ?? summary
        errorMessage = nil
    }
}

struct ArticleDetailView: View {
    let article: ArticleSummary
    @StateObject private var viewModel = ArticleDetailViewModel()
    @StateObject private var favStore = FavoritesStore.shared
    @State private var relatedPlaces: [Place] = []
    @Environment(\.openURL) private var openURL
    @State private var network = NetworkStatus.shared
    @State private var showingOfflineAlert = false

    private func openExternal(_ url: URL) {
        if network.isOffline {
            showingOfflineAlert = true
        } else {
            openURL(url)
        }
    }

    var body: some View {
        ScrollView {
            Group {
                if viewModel.isLoading && viewModel.article == nil {
                    loadingView
                } else if let detail = viewModel.article {
                    articleContent(detail)
                } else if let error = viewModel.errorMessage {
                    errorView(error: error)
                }
            }
            .padding(.horizontal, DesignSystem.Space.lg)
            .padding(.top, DesignSystem.Space.sm)
            .padding(.bottom, DesignSystem.Space.xxl)
        }
        .navigationTitle("Story")
        // 正文里的 markdown 链接由 AttributedString 直接变成可点区域，绕开
        // openExternal 那道闸门：飞行模式下点一下就是 Safari 报错页。
        // 在这里注入同一个守卫，Text 内的链接才会走离线提示。
        .environment(\.openURL, OpenURLAction { url in
            if network.isOffline {
                showingOfflineAlert = true
                return .handled
            }
            return .systemAction
        })
        .toolbarBackground(.ultraThinMaterial, for: .bottomBar)
        .modernListBackground()
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 4) {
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
                            .foregroundStyle(favStore.isSaved(article.id) ? DesignSystem.warmAmber : DesignSystem.accent)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(favStore.isSaved(article.id) ? "Remove bookmark" : "Bookmark story")
                    if let url = ContentClient.shared.canonicalURL(for: article) {
                        ShareLink(item: url)
                            .tint(DesignSystem.accent)
                    }
                }
            }
            ToolbarItem(placement: .bottomBar) {
                if let url = ContentClient.shared.canonicalURL(for: article) {
                    Button {
                        openExternal(url)
                    } label: {
                        Label("Open on realwuhan.com", systemImage: "safari")
                    }
                    .tint(DesignSystem.accent)
                }
            }
            #endif
        }
        .alert("Offline", isPresented: $showingOfflineAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This link needs the internet. Everything else in RealWuhan works offline.")
        }
        .task {
            await viewModel.load(article: article)
            // 缓存只在联网 seed 过之后才有内容：首装断网进故事，这里永远是空数组，
            // 「Places in this story」一节凭空消失。包里的 places.json 本来就有
            // 同一批 post 字段，缓存空了就直接读包，别把离线用户当成武汉没有景点。
            let cached = (try? FileCacheStore.loadPlaces()) ?? []
            let pool = cached.isEmpty ? ContentClient.shared.bundledPlaces() : cached
            relatedPlaces = pool.filter { $0.post == article.slug }
        }
    }

    // MARK: - Content

    @ViewBuilder
    private func articleContent(_ article: Article) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.lg) {
            if let cover = article.images?.first {
                BundledArticleImage(path: cover.src, alt: cover.alt)
                    .frame(maxWidth: .infinity)
                    .frame(height: 210)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                    .accessibilityLabel(cover.alt)
            }

            VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                Text(article.title)
                    .font(DesignSystem.Typeface.title2)
                    .foregroundStyle(DesignSystem.textPrimary)
                    .allowsTightening(true)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("article.title")

                if let checked = article.lastChecked,
                   let formatted = FormattingHelpers.shortDateString(fromISODate: checked) {
                    Label("Last checked \(formatted)", systemImage: "checkmark.seal")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.river)
                } else {
                    Text("Updated \(FormattingHelpers.shortDateString(from: article.updatedAt))")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textTertiary)
                }
            }

            bodyView(article)

            if !relatedPlaces.isEmpty {
                relatedPlacesSection
            }

            if let url = ContentClient.shared.canonicalURL(for: article) {
                Button {
                    // 走 openExternal：它带离线提示。裸 openURL 在断网时按下去没反应，
                    // 看起来像按钮坏了。
                    openExternal(url)
                } label: {
                    Label("Open on realwuhan.com", systemImage: "safari")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .tint(DesignSystem.textTertiary)
                .padding(.top, DesignSystem.Space.md)
            }
        }
        .padding(DesignSystem.Space.lg)
        .nothingCard()
    }

    /// Bundled place records carry the slug of the story they belong to, so a
    /// neighbourhood or food article can link straight back to its pins.
    @ViewBuilder
    private var relatedPlacesSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Places in this story")

            ForEach(relatedPlaces) { place in
                NavigationLink {
                    PlaceDetailView(place: place)
                } label: {
                    HStack(spacing: DesignSystem.Space.sm) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.body)
                            .foregroundStyle(DesignSystem.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.name)
                                .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                .foregroundStyle(DesignSystem.textPrimary)
                            Text("\(PlaceCategory.displayName(place.category)) · \(place.district)")
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textTertiary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(DesignSystem.textTertiary)
                    }
                    .padding(DesignSystem.Space.md)
                    .nothingCard(cornerRadius: DesignSystem.Radius.md)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, DesignSystem.Space.xs)
    }

    // MARK: - Body

    /// Renders typed blocks one at a time. Typesetting a 20k-character article
    /// as a single `Text` cost a full layout pass and flattened every heading,
    /// list and table into one undifferentiated column.
    @ViewBuilder
    private func bodyView(_ article: Article) -> some View {
        let blocks = article.bodyBlocks ?? []
        if blocks.isEmpty {
            Text("This story has no offline text yet.")
                .font(DesignSystem.Typeface.subheadline)
                .foregroundStyle(DesignSystem.textTertiary)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(blocks) { block in
                    blockView(block)
                }
            }
        }
    }

    @ViewBuilder
    private func blockView(_ block: BodyBlock) -> some View {
        switch block.type {
        case "heading":
            let depth = block.level ?? 2
            FormattingHelpers.renderedBodyText(block.value ?? "")
                .font(depth <= 2 ? DesignSystem.Typeface.title3 : DesignSystem.Typeface.headline)
                .foregroundStyle(DesignSystem.textPrimary)
                .padding(.top, depth <= 2 ? DesignSystem.Space.lg : DesignSystem.Space.md)
                .padding(.bottom, DesignSystem.Space.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

        case "list", "listOrdered":
            let ordered = block.type == "listOrdered"
            VStack(alignment: .leading, spacing: 7) {
                ForEach(Array((block.items ?? []).enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: DesignSystem.Space.sm) {
                        Text(ordered ? "\(index + 1)." : "•")
                            .font(DesignSystem.Typeface.body)
                            .foregroundStyle(DesignSystem.textTertiary)
                            .frame(minWidth: 16, alignment: .trailing)
                        FormattingHelpers.renderedBodyText(item)
                            .font(DesignSystem.Typeface.body)
                            .foregroundStyle(DesignSystem.textPrimary)
                            .lineSpacing(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.bottom, DesignSystem.Space.md)

        case "quote":
            HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(DesignSystem.accent.opacity(0.45))
                    .frame(width: 3)
                FormattingHelpers.renderedBodyText(block.value ?? "")
                    .font(DesignSystem.Typeface.body)
                    .italic()
                    .foregroundStyle(DesignSystem.textSecondary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, DesignSystem.Space.md)

        case "table":
            tableBlock(block)

        case "image":
            VStack(alignment: .leading, spacing: 6) {
                BundledArticleImage(path: block.value, alt: block.caption)
                    .frame(maxWidth: .infinity)
                    .frame(height: 235)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                    .accessibilityLabel(block.caption ?? "")
                if let caption = block.caption, !caption.isEmpty {
                    Text(caption)
                        .font(DesignSystem.Typeface.caption2)
                        .foregroundStyle(DesignSystem.textTertiary)
                }
            }
            .padding(.vertical, DesignSystem.Space.sm)

        case "code":
            // 等宽代码没有可断的空格，窄屏上只会从卡片边缘溢出或被打断。
            // 和表格块一样横向滚动，行宽保持原样。
            ScrollView(.horizontal, showsIndicators: false) {
                Text(block.value ?? "")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(DesignSystem.textPrimary)
                    .fixedSize(horizontal: true, vertical: true)
                    .padding(.vertical, 4)
            }
            .padding(.horizontal, DesignSystem.Space.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                    .fill(DesignSystem.surfaceMuted)
            )
            .padding(.bottom, DesignSystem.Space.md)

        case "divider":
            Rectangle()
                .fill(DesignSystem.hairline)
                .frame(height: 0.5)
                .padding(.vertical, DesignSystem.Space.md)

        default:
            if let value = block.value, !value.isEmpty {
                FormattingHelpers.renderedBodyText(value)
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textPrimary)
                    .lineSpacing(4)
                    .padding(.bottom, DesignSystem.Space.md)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func tableBlock(_ block: BodyBlock) -> some View {
        let rows = block.items ?? []
        return ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(spacing: DesignSystem.Space.md) {
                        ForEach(Array(tableCells(row).enumerated()), id: \.offset) { _, cell in
                            Text(cell)
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(index == 0 ? DesignSystem.textPrimary : DesignSystem.textSecondary)
                                .frame(minWidth: 104, alignment: .leading)
                        }
                    }
                    .padding(.vertical, 7)
                    if index == 0 {
                        Rectangle().fill(DesignSystem.hairline).frame(height: 0.5)
                    }
                }
            }
            .padding(.horizontal, DesignSystem.Space.md)
            .padding(.vertical, DesignSystem.Space.xs)
        }
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                .fill(DesignSystem.surfaceMuted)
        )
        .padding(.bottom, DesignSystem.Space.md)
    }

    private func tableCells(_ row: String) -> [String] {
        row
            .trimmingCharacters(in: CharacterSet(charactersIn: "|"))
            .components(separatedBy: "|")
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    // MARK: - States

    private var loadingView: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            ProgressView()
                .tint(DesignSystem.accent)
            Text("Loading article…")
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
            if let url = ContentClient.shared.canonicalURL(for: article) {
                // 裸 Link 不过离线守卫：断网时按下去只会把 Safari 推到一个报错页，
                // 这屏本来就是「正文加载失败」，更该说清楚联网才看得到。
                Button {
                    openExternal(url)
                } label: {
                    Label("Open on realwuhan.com", systemImage: "safari")
                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                        .foregroundStyle(DesignSystem.textTertiary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(DesignSystem.Space.lg)
        .nothingCard()
    }
}
