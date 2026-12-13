import SwiftUI
import UIKit
import DeeplogCore
import DeeplogUI

/// 海报模板。年轮数据到位时，sheet 内可切换到年轮模板并导出。
enum PosterTemplate: Hashable {
    case session
    case annual
}

/// 年轮海报所需的数据，由 InsightsView 从真实会话聚合后传入。
struct AnnualPosterData {
    let year: Int
    let days: [AnnualRingDay]
    let totalHours: Double
    let activeDays: Int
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
                    .foregroundStyle(theme.accent)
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
                if let focusLine, !focusLine.isEmpty {
                    Text("“\(focusLine)”")
                        .font(.system(size: 30, weight: .medium).italic())
                        .foregroundStyle(theme.foreground.opacity(0.75))
                        .lineLimit(2)
                        .padding(.top, 30)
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

/// 海报分享 sheet：预览 + ShareLink + 存入相册。
@MainActor
struct SharePosterSheet: View {
    @Environment(\.dismiss) private var dismiss
    let theme: Theme
    let title: String
    let hours: Double
    let targetHours: Double?
    let focusLine: String?
    let dateText: String
    /// 里程碑一句话（跨过 10/25/50/100… 小时时才有）。
    /// 只显示在 sheet 里、**不画进海报图片**——分享出去的是这次练习，
    /// 不是一张成就证书。
    var milestoneLine: String? = nil
    /// 年轮海报数据。nil 时只显示原有的会话/月度海报模板。
    let annual: AnnualPosterData?

    @State private var posterImage: UIImage?
    @State private var template: PosterTemplate
    @State private var saveState: SaveState = .idle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 手指拖动位移（clamp 到 ±120），映射成 ±6° 的 3D 微倾。
    @State private var tilt: CGSize = .zero

    private enum SaveState {
        case idle, saved
    }

    /// 保留原有调用点；传入 annual 时默认直接落在年轮模板，省去用户再切一次。
    init(
        theme: Theme,
        title: String,
        hours: Double,
        targetHours: Double?,
        focusLine: String?,
        dateText: String,
        milestoneLine: String? = nil,
        annual: AnnualPosterData? = nil
    ) {
        self.theme = theme
        self.title = title
        self.hours = hours
        self.targetHours = targetHours
        self.focusLine = focusLine
        self.dateText = dateText
        self.milestoneLine = milestoneLine
        self.annual = annual
        _template = State(initialValue: annual == nil ? .session : .annual)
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
                            .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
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
                                    : LocalizedStringKey("Practice poster preview")
                            ))

                        if annual != nil {
                            Picker("Share poster", selection: $template) {
                                Text("Session poster").tag(PosterTemplate.session)
                                Text("Annual focus rings").tag(PosterTemplate.annual)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .padding(.horizontal, 20)
                        }

                        if let milestoneLine {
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
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(theme.accent)
                                Button {
                                    saveToPhotos(image)
                                } label: {
                                    Label(saveState == .saved ? LocalizedStringKey("Saved") : LocalizedStringKey("Save"), systemImage: saveState == .saved ? "checkmark" : "square.and.arrow.down")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .tint(theme.accent)
                            }
                        }
                        .controlSize(.large)
                        .font(.body.weight(.semibold))
                        .padding(.horizontal, 20)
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
        }
        .preferredColorScheme(theme.appearance == .dark ? .dark : .light)
    }

    private func renderPoster() {
        let image: UIImage?
        if template == .annual, let annual {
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
        } else {
            let renderer = ImageRenderer(
                content: PosterView(
                    theme: theme,
                    title: title,
                    hours: hours,
                    targetHours: targetHours,
                    focusLine: focusLine,
                    dateText: dateText
                )
            )
            renderer.scale = 3
            image = renderer.uiImage
        }
        posterImage = image
    }

    private func saveToPhotos(_ image: UIImage) {
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        saveState = .saved
    }
}
