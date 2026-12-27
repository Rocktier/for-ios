import SwiftUI
import UIKit
import Photos
import DeeplogCore
import DeeplogUI

/// 海报模板。年轮 / 总账 / 单作品工时小票数据到位时，sheet 内可切换对应模板并导出。
enum PosterTemplate: Hashable {
    case session
    case annual
    /// Master Receipt / Honest Evidence Card：总账式证据卡，所有数字来自真实会话。
    case evidence
    /// Craft Receipt：单个练习作品/技能点的诚实工时凭证。
    case craftReceipt
}

/// 年轮海报所需的数据，由 InsightsView 从真实会话聚合后传入。
struct AnnualPosterData {
    let year: Int
    let days: [AnnualRingDay]
    let totalHours: Double
    let activeDays: Int
}

/// 单作品工时小票（Craft Receipt）所需的数据，由 ProjectDetailView Dossier 聚合传入。
struct CraftReceiptData: Identifiable {
    let id = UUID()
    let projectTitle: String
    let focusTitle: String
    let totalHours: Double
    let sessionCount: Int
    let unbrokenRatio: Double?
    let latestReflection: String?
    let lastPracticedAt: Date
}

/// 分享海报（Phase 2，定调 record for yourself）：
/// 把一段长期投入渲染成图片卡——只有数字与记录，没有炫耀性文案。
/// 渲染尺寸 600×800（scale 3 → 1800×2400），内容全部来自真实聚合数据。
struct PosterView: View {
    let theme: Theme
    let title: String
    let hours: Double
    let targetHours: Double?
    let focusLine: String?
    let dateText: String
    /// 该项目累计时长（nil = 不画）。会话本身只是几十分钟，
    /// 海报中间留白一大块只放一个数字，看不出这是长期里的一次；
    /// 补上累计，这张图才自己讲得清「又攒了一次」。
    var totalHours: Double? = nil
    /// 里程碑一句话（nil = 不画；年轮与总账模板各有自己的合计，不重复画）。
    ///
    /// 跨线那一刻正是这张海报的由头，此前它只活在 sheet 的脚注里：
    /// 图片本身一句不提，分享出去只看见一个数字，没人知道这次有什么不一样。
    var milestoneLine: String? = nil

    /// 不足 1 小时按分钟显示。
    /// "0.4 h" 是把秒折算成小时再四舍五入的产物：数字很精确，意思很含糊——
    /// 分享出去别人还得自己心算 0.4×60。25 分钟就说 25 分钟。
    private var bigValue: String {
        guard hours < 1 else { return Format.hours(hours) }
        return "\(max(1, Int((hours * 60).rounded())))"
    }

    private var bigUnit: String {
        hours < 1 ? "min" : "h"
    }

    var body: some View {
        ZStack {
            theme.background
            VStack(alignment: .leading, spacing: 0) {
                Text(dateText.uppercased())
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(theme.accentText)
                    .kerning(3)
                Spacer(minLength: 60)
                Text(title)
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(bigValue)
                        .font(.system(size: 120, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(theme.foreground)
                    Text(bigUnit)
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(theme.foreground.opacity(0.75))
                    if let target = targetHours, target > 0 {
                        Text("of \(Int(target)) h")
                            .font(.system(size: 34, weight: .medium))
                            .foregroundStyle(theme.foreground.opacity(0.55))
                    }
                }
                if let target = targetHours, target > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(theme.foreground.opacity(0.15))
                            Capsule()
                                .fill(theme.accent)
                                .frame(width: max(0, geo.size.width * min(1, hours / target)))
                        }
                    }
                    .frame(height: 14)
                    // 海报是给人看的，不是给人量的：0.4% 的填充在这张图里只是
                    // 贴边的一条细线，和引文的字头还会撞在一起。留出呼吸。
                    .padding(.top, 10)
                }
                if let totalHours, totalHours > 0 {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Total")
                            .font(.system(size: 20, weight: .medium))
                            .kerning(3)
                            .foregroundStyle(theme.foreground.opacity(0.5))
                        Text(Format.naturalDuration(hours: totalHours))
                            .font(.system(size: 40, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(theme.foreground.opacity(0.85))
                    }
                    .padding(.top, 40)
                }
                if let focusLine, !focusLine.isEmpty {
                    Text("“\(focusLine)”")
                        .font(.system(size: 30, weight: .medium).italic())
                        .foregroundStyle(theme.foreground.opacity(0.75))
                        .lineLimit(2)
                        .padding(.top, 30)
                }
                if let milestoneLine, !milestoneLine.isEmpty {
                    // 和引文块同一条强调色竖线：海报上只有这一处用强调色，
                    // 视线从大数字下来正好落在这儿。
                    HStack(alignment: .top, spacing: 16) {
                        Capsule().fill(theme.accent).frame(width: 4)
                        Text(verbatim: milestoneLine)
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(theme.foreground.opacity(0.88))
                            .lineLimit(3)
                    }
                    .padding(.top, 34)
                }
                Spacer(minLength: 40)
                Rectangle()
                    .fill(theme.foreground.opacity(0.18))
                    .frame(height: 1)
                HStack {
                    Text("DEEPLOG")
                        .font(.system(size: 26, weight: .semibold))
                        .kerning(6)
                        .foregroundStyle(theme.foreground.opacity(0.85))
                    Spacer()
                    Text("record for yourself")
                        .font(.system(size: 26, weight: .medium).italic())
                        .foregroundStyle(theme.foreground.opacity(0.55))
                }
                .padding(.top, 24)
            }
            .padding(56)
        }
        .frame(width: 600, height: 800)
    }
}

/// Master Receipt / Honest Evidence Card：Receiptify 风格的总账小票。
/// 只列事实：总时长、Deep Mode 次数、未中断占比、最长单次、距 100h / 1,000h 的差值。
/// 尺寸与会话海报一致（600×800，scale 3 → 1800×2400），走同一套 ImageRenderer 导出。
struct EvidenceCardPoster: View {
    let card: EvidenceCard
    let theme: Theme
    let dateText: String
    /// 免费版证据卡只汇总最近 30 天：标题与副标题跟着收窄口径。
    var windowDays: Int? = nil

    private var titleKey: LocalizedStringKey {
        windowDays == nil ? "Your full record" : "Your 30-day record"
    }

    private var subtitleKey: LocalizedStringKey {
        windowDays == nil ? "Every session on one card" : "Every session from the last 30 days on one card"
    }

    private var unbrokenValue: String {
        guard let ratio = card.unbrokenFocusRatio else { return "—" }
        return "\(Int((ratio * 100).rounded()))%"
    }

    var body: some View {
        ZStack {
            theme.background
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: "DEEPLOG")
                        .font(.system(size: 20, weight: .semibold))
                        .kerning(4)
                        .foregroundStyle(theme.foreground.opacity(0.85))
                    Spacer()
                    Text(dateText.uppercased())
                        .font(.system(size: 17, weight: .medium, design: .monospaced))
                        .foregroundStyle(theme.foreground.opacity(0.55))
                }

                Text(titleKey)
                    .font(.system(size: 52, weight: .bold))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(2)
                    .minimumScaleFactor(0.62)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 16)
                Text(subtitleKey)
                    .font(.system(size: 18, weight: .semibold))
                    .kerning(2.5)
                    .textCase(.uppercase)
                    .foregroundStyle(theme.accentText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.65)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)

                dashedDivider
                    .padding(.vertical, 18)

                VStack(spacing: 13) {
                    row(label: "Total hours logged", value: "\(Format.hours(card.totalHours)) h", emphasized: true)
                    row(label: "Sessions", value: "\(card.sessionCount)")
                    row(label: "Deep Mode sessions", value: "\(card.deepModeSessions)")
                    row(label: "Unbroken focus", value: unbrokenValue)
                    row(label: "Longest session", value: Format.naturalDuration(hours: card.longestSessionSeconds / 3600))
                }

                dashedDivider
                    .padding(.vertical, 18)

                Text("Milestones")
                    .font(.system(size: 15, weight: .semibold))
                    .kerning(2.5)
                    .textCase(.uppercase)
                    .foregroundStyle(theme.foreground.opacity(0.5))

                VStack(spacing: 14) {
                    milestoneRow(goal: 100, remaining: card.hoursTo100, reached: card.reached100)
                    milestoneRow(goal: 1000, remaining: card.hoursTo1000, reached: card.reached1000)
                }
                .padding(.top, 12)

                Spacer(minLength: 12)

                dashedDivider
                    .padding(.bottom, 14)

                HStack(alignment: .firstTextBaseline) {
                    Text("record for yourself")
                        .font(.system(size: 20, weight: .medium).italic())
                        .foregroundStyle(theme.foreground.opacity(0.55))
                    Spacer()
                    Text(verbatim: "DEEPLOG")
                        .font(.system(size: 18, weight: .semibold))
                        .kerning(5)
                        .foregroundStyle(theme.foreground.opacity(0.85))
                }
            }
            .padding(46)
        }
        .frame(width: 600, height: 800)
    }

    private var dashedDivider: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: .zero)
                path.addLine(to: CGPoint(x: geo.size.width, y: 0))
            }
            .stroke(theme.foreground.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
        }
        .frame(height: 1.5)
    }

    private func row(label: LocalizedStringKey, value: String, emphasized: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(theme.foreground.opacity(0.62))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            Text(verbatim: value)
                .font(.system(size: emphasized ? 32 : 22, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(emphasized ? theme.accentText : theme.foreground)
                .lineLimit(1)
        }
    }

    private func milestoneRow(goal: Int, remaining: Double, reached: Bool) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(goal == 100 ? LocalizedStringKey("To 100 h") : LocalizedStringKey("To 1,000 h"))
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(theme.foreground.opacity(0.75))
                Spacer(minLength: 8)
                if reached {
                    Text("Reached")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(theme.accentText)
                } else {
                    Text(verbatim: "\(Format.hours(remaining)) h")
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(theme.foreground)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.foreground.opacity(0.12))
                    Capsule()
                        .fill(theme.accent)
                        .frame(width: max(4, geo.size.width * min(1, card.totalHours / Double(goal))))
                }
            }
            .frame(height: 8)
        }
    }
}

/// Craft Receipt：单作品/单技能点的诚实工时凭证小票（600×800，scale 3 → 1800×2400）。
struct CraftReceiptPoster: View {
    let data: CraftReceiptData
    let theme: Theme
    let dateText: String
    var includeReflection: Bool = true
    var hideBranding: Bool = false

    private var unbrokenText: String {
        guard let ratio = data.unbrokenRatio else { return "—" }
        return "\(Int((ratio * 100).rounded()))%"
    }

    var body: some View {
        ZStack {
            theme.background
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("CRAFT RECEIPT")
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .kerning(3.5)
                        .foregroundStyle(theme.accentText)
                    Spacer()
                    Text(dateText.uppercased())
                        .font(.system(size: 16, weight: .medium, design: .monospaced))
                        .foregroundStyle(theme.foreground.opacity(0.55))
                }

                Text(data.projectTitle.uppercased())
                    .font(.system(size: 18, weight: .medium))
                    .kerning(2.5)
                    .foregroundStyle(theme.foreground.opacity(0.55))
                    .padding(.top, 22)

                Text(data.focusTitle)
                    .font(.system(size: 52, weight: .bold))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(2)
                    .minimumScaleFactor(0.58)
                    .padding(.top, 6)

                dashedRule
                    .padding(.vertical, 24)

                VStack(spacing: 16) {
                    metricRow(label: "Hours invested", value: "\(Format.hours(data.totalHours)) h", prominent: true)
                    metricRow(label: "Sessions", value: "\(data.sessionCount)")
                    metricRow(label: "Unbroken focus", value: unbrokenText)
                    metricRow(label: "Record integrity", value: String(localized: "100% logged offline"))
                }

                if includeReflection, let note = data.latestReflection, !note.isEmpty {
                    dashedRule
                        .padding(.vertical, 24)

                    Text("LATEST REFLECTION")
                        .font(.system(size: 14, weight: .semibold))
                        .kerning(2.4)
                        .foregroundStyle(theme.foreground.opacity(0.5))

                    HStack(alignment: .top, spacing: 14) {
                        Capsule().fill(theme.accent).frame(width: 4)
                        Text("“\(note)”")
                            .font(.system(size: 25, weight: .medium).italic())
                            .foregroundStyle(theme.foreground.opacity(0.84))
                            .lineLimit(3)
                    }
                    .padding(.top, 12)
                }

                Spacer(minLength: 20)

                if !hideBranding {
                    dashedRule
                        .padding(.bottom, 16)
                    HStack {
                        Text("record for yourself")
                            .font(.system(size: 20, weight: .medium).italic())
                            .foregroundStyle(theme.foreground.opacity(0.55))
                        Spacer()
                        Text(verbatim: "DEEPLOG")
                            .font(.system(size: 18, weight: .semibold))
                            .kerning(5)
                            .foregroundStyle(theme.foreground.opacity(0.85))
                    }
                }
            }
            .padding(48)
        }
        .frame(width: 600, height: 800)
    }

    private var dashedRule: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: .zero)
                path.addLine(to: CGPoint(x: geo.size.width, y: 0))
            }
            .stroke(theme.foreground.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
        }
        .frame(height: 1.5)
    }

    private func metricRow(label: LocalizedStringKey, value: String, prominent: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(theme.foreground.opacity(0.62))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            Text(verbatim: value)
                .font(.system(size: prominent ? 36 : 22, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(prominent ? theme.accentText : theme.foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

/// 海报分享 sheet：预览 + ShareLink + 存入相册。
@MainActor
struct SharePosterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    let theme: Theme
    let title: String
    let hours: Double
    let targetHours: Double?
    let focusLine: String?
    let dateText: String
    /// 里程碑一句话（跨过 10/25/50/100… 小时时才有）。
    /// 会话模板直接画进导出图片；年轮与总账模板不画，只在 sheet 里留脚注。
    var milestoneLine: String? = nil
    /// 会话海报上的项目累计时长（nil = 不画）。
    var totalHours: Double? = nil
    /// 年轮海报数据。nil 时只显示原有的会话/月度海报模板。
    let annual: AnnualPosterData?
    /// 诚实证据卡数据（Master Receipt）。nil 时不提供该模板。
    let evidence: EvidenceCard?
    /// 证据卡的数据窗口（nil = 全部历史；免费版传 30，让标题与预览口径一致）。
    let evidenceWindowDays: Int?
    /// 单作品工时小票数据（Craft Receipt）。nil 时不提供该模板。
    let craftReceipt: CraftReceiptData?

    @State private var posterImage: UIImage?
    @State private var template: PosterTemplate
    @State private var includeCraftReflection = true
    @State private var hideCraftBranding = false
    @State private var saveState: SaveState = .idle
    @State private var saveError: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 手指拖动位移（clamp 到 ±120），映射成 ±6° 的 3D 微倾。
    @State private var tilt: CGSize = .zero

    private enum SaveState {
        case idle, saving, saved, failed
    }

    /// 保留原有调用点；传入 annual 时默认直接落在年轮模板，传入 craftReceipt 默认落在单作品小票。
    init(
        theme: Theme,
        title: String,
        hours: Double,
        targetHours: Double?,
        focusLine: String?,
        dateText: String,
        milestoneLine: String? = nil,
        totalHours: Double? = nil,
        annual: AnnualPosterData? = nil,
        evidence: EvidenceCard? = nil,
        evidenceWindowDays: Int? = nil,
        craftReceipt: CraftReceiptData? = nil,
        initialTemplate: PosterTemplate? = nil
    ) {
        self.theme = theme
        self.title = title
        self.hours = hours
        self.targetHours = targetHours
        self.focusLine = focusLine
        self.dateText = dateText
        self.milestoneLine = milestoneLine
        self.totalHours = totalHours
        self.annual = annual
        self.evidence = evidence
        self.evidenceWindowDays = evidenceWindowDays
        self.craftReceipt = craftReceipt
        let defaultTemplate: PosterTemplate
        if craftReceipt != nil {
            defaultTemplate = .craftReceipt
        } else if annual != nil {
            defaultTemplate = .annual
        } else {
            defaultTemplate = .session
        }
        _template = State(initialValue: initialTemplate ?? defaultTemplate)
    }

    /// 拖动 → 角度：120pt 对应 6°，超出即夹住，海报不会被拧成纸片。
    private func degrees(_ translation: CGFloat) -> Double {
        Double(max(-6, min(6, translation / 20)))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let image = posterImage {
                    VStack(spacing: 20) {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .overlay {
                                // 8% 斜向相纸高光：随拖动掠过，静止时几乎不可见。
                                if !reduceMotion {
                                    LinearGradient(
                                        colors: [.white.opacity(0), .white.opacity(0.08), .white.opacity(0)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    .offset(x: tilt.width * 1.4, y: tilt.height * 1.4)
                                    .allowsHitTesting(false)
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                            .rotation3DEffect(
                                .degrees(reduceMotion ? 0 : degrees(tilt.width)),
                                axis: (x: 0, y: 1, z: 0),
                                perspective: 0.5
                            )
                            .rotation3DEffect(
                                .degrees(reduceMotion ? 0 : degrees(-tilt.height)),
                                axis: (x: 1, y: 0, z: 0),
                                perspective: 0.5
                            )
                            .shadow(color: Color(red: 0.08, green: 0.08, blue: 0.08).opacity(0.25), radius: 18, y: 8)
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        guard !reduceMotion else { return }
                                        tilt = CGSize(
                                            width: max(-120, min(120, value.translation.width)),
                                            height: max(-120, min(120, value.translation.height))
                                        )
                                    }
                                    .onEnded { _ in
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.72)) {
                                            tilt = .zero
                                        }
                                    }
                            )
                            .accessibilityLabel(Text(
                                template == .annual
                                    ? LocalizedStringKey("Annual focus rings")
                                    : template == .craftReceipt
                                        ? LocalizedStringKey("Craft receipt")
                                    : template == .evidence
                                        ? (evidenceWindowDays == nil
                                            ? LocalizedStringKey("Your full record")
                                            : LocalizedStringKey("Your 30-day record"))
                                        : LocalizedStringKey("Practice poster preview")
                            ))

                        if annual != nil || evidence != nil || craftReceipt != nil {
                            Picker("Share poster", selection: $template) {
                                Text("Session poster").tag(PosterTemplate.session)
                                if craftReceipt != nil {
                                    Text("Craft receipt").tag(PosterTemplate.craftReceipt)
                                }
                                if annual != nil {
                                    Text("Annual focus rings").tag(PosterTemplate.annual)
                                }
                                if evidence != nil {
                                    Text(evidenceWindowDays == nil
                                        ? LocalizedStringKey("Your full record")
                                        : LocalizedStringKey("Your 30-day record"))
                                        .tag(PosterTemplate.evidence)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .padding(.horizontal, 20)
                        }

                        if template == .craftReceipt, let craftReceipt {
                            VStack(spacing: 8) {
                                if let note = craftReceipt.latestReflection, !note.isEmpty {
                                    Toggle("Include latest reflection", isOn: $includeCraftReflection)
                                        .font(.caption.weight(.medium))
                                        .tint(theme.accent)
                                }
                                if app.isUnlocked {
                                    Toggle("Clean footer", isOn: $hideCraftBranding)
                                        .font(.caption.weight(.medium))
                                        .tint(theme.accent)
                                }
                            }
                            .padding(.horizontal, 24)
                        }

                        if let milestoneLine, template != .session {
                            // 会话模板已经把这句话画进预览图了，再在图下重复一行
                            // 只是回声；年轮/总账模板不画它，脚注留着才看得到。
                            Text(milestoneLine)
                                .font(.footnote)
                                .foregroundStyle(theme.foreground.opacity(0.75))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                                // 与完成态那一行同名会让 UI 测试同时命中两个元素
                                // （sheet 盖住完成态，但元素树里两个都还在），故分开命名
                                .accessibilityIdentifier("poster-milestone-line")
                        }

                        HStack(spacing: 16) {
                            if let image = posterImage {
                                ShareLink(
                                    item: Image(uiImage: image),
                                    preview: SharePreview("Deeplog — \(title)", image: Image(uiImage: image))
                                ) {
                                    Label("Share", systemImage: "square.and.arrow.up")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }
                                .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
                                Button {
                                    saveToPhotos(image)
                                } label: {
                                    Label(saveState == .saved ? LocalizedStringKey("Saved") : LocalizedStringKey("Save"), systemImage: saveState == .saved ? "checkmark" : "square.and.arrow.down")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }
                                .buttonStyle(PressableBorderedStyle(tint: theme.accentText))
                                .disabled(saveState == .saving)
                            }
                        }
                        .controlSize(.large)
                        .font(.body.weight(.semibold))
                        .padding(.horizontal, 20)
                        if saveState == .failed {
                            // 失败写在按钮旁边，不留到用户自己去相册里找。
                            // 复用设置页那条已翻译的导出失败文案，不新增 8 语键；
                            // 取色跟项目里既有的警示色一致（.orange），不新造 token。
                            Text("Export failed: \(saveError ?? "")")
                                .font(.footnote)
                                .foregroundStyle(.orange)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                                .padding(.top, 6)
                                .accessibilityIdentifier("poster-save-error")
                        }
                    }
                    .padding(.vertical, 24)
                } else {
                    ProgressView()
                }
            }
            .background(theme.background)
            .navigationTitle("Share poster")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("poster.done")
                }
            }
            .onAppear { renderPoster() }
            .onChange(of: template) { _, _ in renderPoster() }
            .onChange(of: includeCraftReflection) { _, _ in renderPoster() }
            .onChange(of: hideCraftBranding) { _, _ in renderPoster() }
        }
        .preferredColorScheme(theme.appearance == .dark ? .dark : .light)
    }

    private func renderPoster() {
        let image: UIImage?
        if template == .craftReceipt, let craftReceipt {
            let renderer = ImageRenderer(
                content: CraftReceiptPoster(
                    data: craftReceipt,
                    theme: theme,
                    dateText: dateText,
                    includeReflection: includeCraftReflection,
                    hideBranding: app.isUnlocked && hideCraftBranding
                )
            )
            renderer.scale = 3
            image = renderer.uiImage
        } else if template == .annual, let annual {
            let renderer = ImageRenderer(
                content: AnnualRingPoster(
                    year: annual.year,
                    days: annual.days,
                    totalHours: annual.totalHours,
                    activeDays: annual.activeDays,
                    accent: theme.accent,
                    background: theme.background
                )
            )
            renderer.scale = 3
            image = renderer.uiImage
        } else if template == .evidence, let evidence {
            let renderer = ImageRenderer(
                content: EvidenceCardPoster(
                    card: evidence,
                    theme: theme,
                    dateText: dateText,
                    windowDays: evidenceWindowDays
                )
            )
            renderer.scale = 3
            image = renderer.uiImage
        } else {
            let renderer = ImageRenderer(
                content: PosterView(
                    theme: theme,
                    title: title,
                    hours: hours,
                    targetHours: targetHours,
                    focusLine: focusLine,
                    dateText: dateText,
                    totalHours: totalHours,
                    milestoneLine: template == .session ? milestoneLine : nil
                )
            )
            renderer.scale = 3
            image = renderer.uiImage
        }
        posterImage = image
    }

    private func saveToPhotos(_ image: UIImage) {
        // UIImageWriteToSavedPhotosAlbum 是异步的，旧代码却在调用后立刻把状态设成
        // .saved：权限被拒或写盘失败时界面照样打勾，相册里什么都没有。
        // 换 PhotoKit 的 performChanges，它给真实 error，状态只跟 error 走。
        // 权限声明用的是已有的 NSPhotoLibraryAddUsageDescription（add-only），没加新权限。
        saveState = .saving
        saveError = nil
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        } completionHandler: { finished, error in
            DispatchQueue.main.async {
                saveState = finished ? .saved : .failed
                saveError = error?.localizedDescription
            }
        }
    }
}
