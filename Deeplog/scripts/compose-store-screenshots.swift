// 把 CI 跑出的真迹截图合成 App Store v3「暖纸白撞色 + 短钩子 + 单层完整特写」宣传图。
//
// 合规边界（App Review Guidelines 2.3.7）：
//   底图是 CI 在模拟器上跑 App 得到的真实截图（或局部完整卡片裁切），像素内容真实可信；
//   暖纸白画布、短钩子标题、投影圆角框属于营销包装，允许。
//
// 布局：1320×2868（6.9"）。暖纸白渐变画布 (#F7F5F0 -> #EEEBE4) -> Eyebrow + 2-4 词短钩子 + 副标题 -> 圆角投影真迹卡片。
//
// 用法：
//   swift scripts/compose-store-screenshots.swift <真迹截图目录> <输出目录> [语言码] [--walkthrough] [--watch]
// 语言码省略 = en；支持 en / zh-Hans / zh-Hant / ja / ko / de / es / pt-BR / fr。
// --walkthrough = 用 CI 本地化走查产出的 5 张关键页（而非正式 11 张），文件名带语言前缀。
// --watch = 合成 Apple Watch 商店图（深底 + 顶部短钩子 + 圆角真迹卡），
//           输入目录放 CI watchshots 产出的 0N-watch-*.png。
// --watch-size=WxH = 手表画布与校验尺寸，默认 416x496（Series 10/11 46mm，
//           对应 ASC 的 APP_WATCH_SERIES_10）；模拟器落在别的机型时要跟着
//           日志里的 px 改，例如 396x484 = APP_WATCH_SERIES_7、368x448 = APP_WATCH_SERIES_4。

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let watchMode = CommandLine.arguments.contains("--watch")
var watchPixels = (w: 416, h: 496)
if let spec = CommandLine.arguments.first(where: { $0.hasPrefix("--watch-size=") })?.dropFirst(13) {
    let parts = spec.split(separator: "x").compactMap { Int($0) }
    if parts.count == 2 { watchPixels = (parts[0], parts[1]) }
}
// Apple Watch 商店图是定尺寸的（每个 ASC displayType 只吃一个像素组合），画布就是它本身；
// 手机那套 1320×2868 的暖纸白排版在这个尺寸下会糊成一团，所以走独立的深底排版。
let canvasW: CGFloat = watchMode ? CGFloat(watchPixels.w) : 1320
let canvasH: CGFloat = watchMode ? CGFloat(watchPixels.h) : 2868

guard CommandLine.arguments.count >= 3 else {
    print("用法: swift compose-store-screenshots.swift <截图目录> <输出目录> [语言码]")
    exit(2)
}
let srcDir = CommandLine.arguments[1]
let outDir = CommandLine.arguments[2]
let langArg = CommandLine.arguments.dropFirst(3).first(where: { !$0.hasPrefix("--") })
let lang = langArg ?? "en"
let walkthrough = CommandLine.arguments.contains("--walkthrough")

// ---------- 多语言短钩子文案（v3 高张力 2-4 词短句） ----------
// 结构: [语言: [文件名(去掉 .png): (eyebrow, title, subtitle)]]
let copy: [String: [String: (String, String, String)]] = [
    "en": [
        "01-onboarding-value": ("DEEPLOG · HONEST LOG", "See your hours.", "Every session logged. Nothing fake."),
        "02-home": ("DEEPLOG · DAILY PRACTICE", "Hours, not streaks.", "A quiet timer for the craft you love."),
        "03-timer": ("DEEPLOG · FOCUS TIMER", "A quiet timer.", "Start, breathe, stay with the work."),
        "15-completion": ("DEEPLOG · HONEST CLOSURE", "Close honestly.", "Save a note, or discard the session."),
        "05-deepmode": ("DEEPLOG · DEEP MODE", "Zero distractions.", "Full-screen focus with no tab bar."),
        "16-completion-share": ("DEEPLOG · SHARE POSTER", "Yours to keep.", "One clean poster. No badge walls."),
        "07-projects": ("DEEPLOG · PROJECTS", "Track anything.", "One craft or a dozen long-term goals."),
        "08-project-detail": ("DEEPLOG · TIMELINE", "Every hour stays.", "Totals, streaks, and notes behind them."),
        "09-insights": ("DEEPLOG · INSIGHTS", "Real rhythm.", "Heatmap, peak hours, and honest trends."),
        "10-settings": ("DEEPLOG · YOUR SPACE", "Make it yours.", "Eight themes. Your data, exportable."),
        "11-paywall": ("DEEPLOG PRO", "One-time unlock.", "Unlimited projects, full history, CSV export."),
    ],
    "zh-Hans": [
        "01-onboarding-value": ("DEEPLOG · 真实账本", "时间，看得见", "每一小时投入，都真实算数。"),
        "02-home": ("DEEPLOG · 每日练习", "只记小时，不逼打卡", "安静记录你热爱的长期投入。"),
        "03-timer": ("DEEPLOG · 专注计时", "安静的计时器", "按下开始，回到手头的事。"),
        "15-completion": ("DEEPLOG · 诚实收尾", "诚实收尾", "记下一句感受，或整段作废。"),
        "05-deepmode": ("DEEPLOG · 深度模式", "零打扰专注", "全屏沉浸，没有底部栏干扰。"),
        "16-completion-share": ("DEEPLOG · 分享海报", "留给自己的记录", "一张干净海报，没有徽章墙。"),
        "07-projects": ("DEEPLOG · 多项目", "想记什么都行", "一个爱好，或十个长期目标。"),
        "08-project-detail": ("DEEPLOG · 时间线", "每次都算数", "累计总时长与背后的笔记。"),
        "09-insights": ("DEEPLOG · 洞察", "看见真实节律", "年度热力图与时间分配。"),
        "10-settings": ("DEEPLOG · 个性化", "按你的习惯来", "八套主题，随时导出全部 CSV。"),
        "11-paywall": ("DEEPLOG PRO", "一次买断，永久拥有", "无限项目、完整历史与 CSV 导出。"),
    ],
    "zh-Hant": [
        "01-onboarding-value": ("DEEPLOG · 真實帳本", "時間，看得見", "每一小時投入，都真實算數。"),
        "02-home": ("DEEPLOG · 每日練習", "只記小時，不逼打卡", "安靜記錄你熱愛的長期投入。"),
        "03-timer": ("DEEPLOG · 專注計時", "安靜的計時器", "按下開始，回到手邊的事。"),
        "15-completion": ("DEEPLOG · 誠實收尾", "誠實收尾", "記下一句感受，或整段作廢。"),
        "05-deepmode": ("DEEPLOG · 深度模式", "零打擾專注", "全螢幕沉浸，沒有底部列干擾。"),
        "16-completion-share": ("DEEPLOG · 分享海報", "留給自己的記錄", "一張乾淨海報，沒有徽章牆。"),
        "07-projects": ("DEEPLOG · 多專案", "想記什麼都行", "一個嗜好，或十個長期目標。"),
        "08-project-detail": ("DEEPLOG · 時間線", "每次都算數", "累計總時長與背後的筆記。"),
        "09-insights": ("DEEPLOG · 洞察", "看見真實節律", "年度熱力圖與時間分配。"),
        "10-settings": ("DEEPLOG · 個人化", "按你的習慣來", "八套主題，隨時匯出全部 CSV。"),
        "11-paywall": ("DEEPLOG PRO", "一次買斷，永久擁有", "無限專案、完整歷史與 CSV 匯出。"),
    ],
    "ja": [
        "01-onboarding-value": ("DEEPLOG · LOG", "積み上げが見える", "注いだ時間は、すべて残る。"),
        "02-home": ("DEEPLOG · DAILY", "連続より、時間を", "静かなタイマーで練習を記録。"),
        "03-timer": ("DEEPLOG · TIMER", "静かなタイマー", "始めて、目の前の作業に集中。"),
        "15-completion": ("DEEPLOG · CLOSURE", "正直に締めくくる", "振り返りを残すか、破棄するか。"),
        "05-deepmode": ("DEEPLOG · DEEP MODE", "迷いのない集中", "タブバーなし、全画面フォーカス。"),
        "16-completion-share": ("DEEPLOG · POSTER", "自分のための記録", "一枚のポスター。バッジは不要。"),
        "07-projects": ("DEEPLOG · PROJECTS", "何でも記録", "ひとつでも、十個でも。"),
        "08-project-detail": ("DEEPLOG · TIMELINE", "毎回が積み上がる", "累計と日々のメモをそのままに。"),
        "09-insights": ("DEEPLOG · INSIGHTS", "本当のリズム", "ヒートマップと時間の行方。"),
        "10-settings": ("DEEPLOG · THEMES", "自分らしく", "8つのテーマとCSV書き出し。"),
        "11-paywall": ("DEEPLOG PRO", "買い切りでずっと", "プロジェクト無制限・全履歴・CSV。"),
    ],
    "ko": [
        "01-onboarding-value": ("DEEPLOG · LOG", "쌓임이 보입니다", "들인 시간은 모두 기록됩니다."),
        "02-home": ("DEEPLOG · DAILY", "연속보다 시간", "조용한 타이머로 연습을 기록하세요."),
        "03-timer": ("DEEPLOG · TIMER", "조용한 타이머", "시작하고 작업에만 머무르세요."),
        "15-completion": ("DEEPLOG · CLOSURE", "정직하게 마무리", "메모를 남기거나 완전히 비우세요."),
        "05-deepmode": ("DEEPLOG · DEEP MODE", "방해 없는 몰입", "탭 바 없는 전체 화면 집중."),
        "16-completion-share": ("DEEPLOG · POSTER", "나를 위한 기록", "깔끔한 포스터 한 장."),
        "07-projects": ("DEEPLOG · PROJECTS", "무엇이든 기록", "하나든 열 개든 자유롭게."),
        "08-project-detail": ("DEEPLOG · TIMELINE", "모든 시간이 남아요", "누적 시간과 그날의 기록."),
        "09-insights": ("DEEPLOG · INSIGHTS", "나의 리듬 보기", "히트맵과 시간 분포를 한눈에."),
        "10-settings": ("DEEPLOG · THEMES", "내 방식대로", "8가지 테마와 CSV 내보내기."),
        "11-paywall": ("DEEPLOG PRO", "한 번 결제로 평생", "무제한 프로젝트, 전체 기록, CSV."),
    ],
    "de": [
        "01-onboarding-value": ("DEEPLOG · LOGBUCH", "Zeit, sichtbar.", "Jede Stunde zählt, ohne Druck."),
        "02-home": ("DEEPLOG · PRAXIS", "Stunden statt Serien.", "Ein ruhiger Timer für Ihr Handwerk."),
        "03-timer": ("DEEPLOG · TIMER", "Ein leiser Timer.", "Starten und bei der Sache bleiben."),
        "15-completion": ("DEEPLOG · ABSCHLUSS", "Ehrlich beenden.", "Notiz speichern oder verwerfen."),
        "05-deepmode": ("DEEPLOG · DEEP MODE", "Ohne Ablenkung.", "Vollbild-Fokus ohne Tab-Leiste."),
        "16-completion-share": ("DEEPLOG · POSTER", "Für Sie allein.", "Ein klares Poster. Keine Abzeichen."),
        "07-projects": ("DEEPLOG · PROJEKTE", "Alles erfassen.", "Ein Projekt oder ein Dutzend."),
        "08-project-detail": ("DEEPLOG · VERLAUF", "Jede Session zählt.", "Summen und Notizen im Blick."),
        "09-insights": ("DEEPLOG · EINBLICKE", "Echter Rhythmus.", "Heatmap, Tageszeit und Verteilung."),
        "10-settings": ("DEEPLOG · DESIGN", "Ganz nach Ihnen.", "Acht Designs und CSV-Export."),
        "11-paywall": ("DEEPLOG PRO", "Einmal freischalten.", "Unbegrenzte Projekte und CSV-Export."),
    ],
    "es": [
        "01-onboarding-value": ("DEEPLOG · REGISTRO", "Tu tiempo, visible.", "Cada hora cuenta, sin presión."),
        "02-home": ("DEEPLOG · PRÁCTICA", "Horas, no rachas.", "Un temporizador sereno para lo tuyo."),
        "03-timer": ("DEEPLOG · TIMER", "Un reloj tranquilo.", "Empieza y quédate con tu obra."),
        "15-completion": ("DEEPLOG · CIERRE", "Cierra con verdad.", "Guarda una nota o descártala."),
        "05-deepmode": ("DEEPLOG · DEEP MODE", "Cero distracciones.", "Pantalla completa sin barra inferior."),
        "16-completion-share": ("DEEPLOG · PÓSTER", "Un registro tuyo.", "Un póster limpio. Sin medallas."),
        "07-projects": ("DEEPLOG · PROYECTOS", "Sigue lo que quieras.", "Un oficio o una docena."),
        "08-project-detail": ("DEEPLOG · HISTORIAL", "Cada sesión queda.", "Totales y notas en orden."),
        "09-insights": ("DEEPLOG · RITMO", "Tu ritmo real.", "Mapa de calor y horas clave."),
        "10-settings": ("DEEPLOG · TU ESPACIO", "Hazlo tuyo.", "Ocho temas y exportación CSV."),
        "11-paywall": ("DEEPLOG PRO", "Pago único.", "Proyectos ilimitados y CSV."),
    ],
    "pt-BR": [
        "01-onboarding-value": ("DEEPLOG · REGISTRO", "Seu tempo, visível.", "Cada hora conta, sem pressão."),
        "02-home": ("DEEPLOG · PRÁTICA", "Horas, não ofensivas.", "Um cronômetro calmo para sua arte."),
        "03-timer": ("DEEPLOG · TIMER", "Um timer sereno.", "Comece e fique com o trabalho."),
        "15-completion": ("DEEPLOG · FECHO", "Feche com verdade.", "Salve uma nota ou descarte."),
        "05-deepmode": ("DEEPLOG · DEEP MODE", "Zero distrações.", "Tela cheia sem barra de abas."),
        "16-completion-share": ("DEEPLOG · PÔSTER", "Só para você.", "Um pôster limpo. Sem medalhas."),
        "07-projects": ("DEEPLOG · PROJETOS", "Registre tudo.", "Um projeto ou uma dúzia."),
        "08-project-detail": ("DEEPLOG · HISTÓRICO", "Cada sessão fica.", "Totais e notas reunidos."),
        "09-insights": ("DEEPLOG · RITMO", "Seu ritmo real.", "Mapa de calor e horários."),
        "10-settings": ("DEEPLOG · SEU ESPAÇO", "Do seu jeito.", "Oito temas e exportação CSV."),
        "11-paywall": ("DEEPLOG PRO", "Compra única.", "Projetos ilimitados e CSV."),
    ],
    "fr": [
        "01-onboarding-value": ("DEEPLOG · JOURNAL", "Votre temps, visible.", "Chaque heure compte, sans pression."),
        "02-home": ("DEEPLOG · PRATIQUE", "Des heures, pas des séries.", "Un chrono calme pour votre art."),
        "03-timer": ("DEEPLOG · CHRONO", "Un chrono discret.", "Lancez et restez concentré."),
        "15-completion": ("DEEPLOG · BILAN", "Clôture honnête.", "Gardez une note ou effacez."),
        "05-deepmode": ("DEEPLOG · DEEP MODE", "Zéro distraction.", "Plein écran sans barre d’onglets."),
        "16-completion-share": ("DEEPLOG · AFFICHE", "Pour vous seul.", "Une affiche nette. Sans badges."),
        "07-projects": ("DEEPLOG · PROJETS", "Suivez tout.", "Un projet ou une douzaine."),
        "08-project-detail": ("DEEPLOG · HISTORIQUE", "Chaque heure reste.", "Totaux et notes conservés."),
        "09-insights": ("DEEPLOG · RYTHME", "Votre vrai rythme.", "Carte thermique et créneaux."),
        "10-settings": ("DEEPLOG · ESPACE", "À votre image.", "Huit thèmes et export CSV."),
        "11-paywall": ("DEEPLOG PRO", "Achat unique.", "Projets illimités et export CSV."),
    ],
]

// ---------- v3 暖纸白撞色 Token ----------
let bgTop       = CGColor(red: 0.969, green: 0.961, blue: 0.941, alpha: 1) // #F7F5F0
let bgBottom    = CGColor(red: 0.933, green: 0.922, blue: 0.894, alpha: 1) // #EEEBE4
let titleInk    = CGColor(red: 0.086, green: 0.082, blue: 0.075, alpha: 1) // #161513
let subInk      = CGColor(red: 0.388, green: 0.369, blue: 0.337, alpha: 1) // #635E56
let eyebrowInk  = CGColor(red: 0.427, green: 0.416, blue: 0.384, alpha: 1) // #6D6A62
let frameBorder = CGColor(red: 0.847, green: 0.827, blue: 0.784, alpha: 1) // #D8D3C8
let shadowColor = CGColor(red: 0.086, green: 0.082, blue: 0.075, alpha: 0.16)

func cgY(_ top: CGFloat) -> CGFloat { canvasH - top }

struct ShotSpec {
    let file: String
    /// 若指定，从原图精准裁切局部完整区域（pixel 顶坐标），避开滚动条或 TabBar
    var sourceCropTop: CGRect? = nil
    /// 裁切后卡片在画布上的展示尺寸（nil = 默认手机全屏卡片）
    var cardSize: CGSize? = nil
    /// 手机全屏卡片专用：从原图底部剪掉的空白高度。
    /// 2.1 的付费墙内容只到 y≈2160，整屏渲染会让卡片下三分之一是纯黑。
    var sourceTrimBottom: CGFloat = 0
}

let shots: [ShotSpec] = [
    ShotSpec(file: "01-onboarding-value.png"),
    ShotSpec(file: "02-home.png"),
    ShotSpec(file: "03-timer.png"),
    // 收尾页内容只到 y≈1900，剩下 970 行是纯黑，整屏渲染会让卡片下半张空掉。
    ShotSpec(file: "15-completion.png", sourceTrimBottom: 930),
    ShotSpec(file: "05-deepmode.png"),
    ShotSpec(file: "16-completion-share.png"),
    ShotSpec(file: "07-projects.png"),
    ShotSpec(file: "08-project-detail.png"),
    // 局部特写：2.1 洞察页首屏完整块 = 「Annual focus rings」标题（y 1071..1100）
    // + 整张年度环卡（y 1186..2154）。热力图被 TabBar 压住（走查的 09b 实际没滚成，
    // 与 09 逐字节相同），所以取这张完整卡而不是旧版那截热力图。
    ShotSpec(file: "09-insights.png",
             sourceCropTop: CGRect(x: 60, y: 1045, width: 1200, height: 1130),
             cardSize: CGSize(width: 1128, height: 1062)),
    ShotSpec(file: "10-settings.png"),
    ShotSpec(file: "11-paywall.png", sourceTrimBottom: 668),
]

let walkthroughCopyKey: [String: String] = [
    "01-completion": "15-completion",
    "02-home": "02-home",
    "03-settings": "10-settings",
    "04-projects": "07-projects",
    "05-insights": "09-insights",
]
let walkthroughShots: [ShotSpec] = [
    ShotSpec(file: "01-completion.png"),
    ShotSpec(file: "02-home.png"),
    ShotSpec(file: "03-settings.png"),
    ShotSpec(file: "04-projects.png"),
    // 与上面 `shots` 的 09-insights 同一个版面、同一台 1320×2868 机型，裁切必须一致：
    // 旧的 (16,1790,1272×800) 是上一版热力图的位置，如今落在年度环卡中段，
    // 切出来上压标题下断图。本地化走查帧换个文件名，版式没变。
    ShotSpec(file: "05-insights.png",
             sourceCropTop: CGRect(x: 60, y: 1045, width: 1200, height: 1130),
             cardSize: CGSize(width: 1128, height: 1062)),
]

// ---------- 字体解析（优先 Geist，回退系统无衬线） ----------
func firstAvailableFont(candidates: [String], size: CGFloat) -> CTFont {
    for name in candidates {
        let font = CTFontCreateWithName(name as CFString, size, nil)
        let actualName = CTFontCopyPostScriptName(font) as String
        if actualName == name || actualName.hasPrefix(name) {
            return font
        }
    }
    return CTFontCreateWithName("HelveticaNeue-Bold" as CFString, size, nil)
}

func fontCandidates(role: String, lang: String) -> [String] {
    switch lang {
    case "zh-Hans", "zh-Hant":
        return role == "title" ? ["PingFangSC-Semibold", "PingFangTC-Semibold"] : ["PingFangSC-Regular"]
    case "ja":
        return role == "title" ? ["HiraginoSans-W6"] : ["HiraginoSans-W3"]
    case "ko":
        return role == "title" ? ["AppleSDGothicNeo-Bold"] : ["AppleSDGothicNeo-Regular"]
    default:
        switch role {
        case "title":
            return ["Geist-Bold", "Geist-SemiBold", "SFProDisplay-Bold", "HelveticaNeue-Bold"]
        case "eyebrow":
            return ["Geist-SemiBold", "Geist-Medium", "SFProText-Semibold", "HelveticaNeue-Medium"]
        default:
            return ["Geist-Regular", "SFProText-Regular", "HelveticaNeue"]
        }
    }
}

func measure(_ string: String, font: CTFont) -> CGFloat {
    let attrs = [kCTFontAttributeName: font] as CFDictionary
    guard let s = CFAttributedStringCreate(nil, string as CFString, attrs) else { return 0 }
    return CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(s), .useOpticalBounds).width
}

func fittedFont(_ text: String, candidates: [String], size: CGFloat,
                maxWidth: CGFloat, minSize: CGFloat) -> CTFont {
    var fontSize = size
    var font = firstAvailableFont(candidates: candidates, size: fontSize)
    var width = measure(text, font: font)
    var guardCount = 0
    while width > maxWidth && fontSize > minSize && guardCount < 24 {
        fontSize = max(minSize, fontSize * (maxWidth / width) * 0.99)
        font = firstAvailableFont(candidates: candidates, size: fontSize)
        width = measure(text, font: font)
        guardCount += 1
    }
    return font
}

func drawCenteredText(_ string: String, font: CTFont, color: CGColor,
                      top: CGFloat, on ctx: CGContext) {
    let attrs = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: color] as CFDictionary
    guard let s = CFAttributedStringCreate(nil, string as CFString, attrs) else { return }
    let line = CTLineCreateWithAttributedString(s)
    let b = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
    let x = (canvasW - b.width) / 2 - b.origin.x
    ctx.textPosition = CGPoint(x: x, y: cgY(top) - CTFontGetAscent(font))
    CTLineDraw(line, ctx)
}

func resolveSource(_ file: String) -> String? {
    let fm = FileManager.default
    let plain = "\(srcDir)/\(file)"
    if fm.fileExists(atPath: plain) { return plain }
    let prefixed = "\(srcDir)/\(lang)-\(file)"
    if fm.fileExists(atPath: prefixed) { return prefixed }
    return nil
}

// ---------- 主流程 ----------
try? FileManager.default.createDirectory(at: URL(fileURLWithPath: outDir),
                                          withIntermediateDirectories: true)

if watchMode {
    // 文案只留 eyebrow + title：416×496 里塞不下三行，副标题会压到截图上。
    let watchCopy: [String: (String, String)] = [
        "01-watch-dial-home": ("DEEPLOG · APPLE WATCH", "Today, on your wrist."),
        "02-watch-ledger": ("WRIST LEDGER", "Hours, not streaks."),
        "03-watch-projects": ("YOUR PROJECTS", "Switch with a tap."),
        "04-watch-deep-mode": ("DEEP MODE", "One commitment. No pause."),
    ]
    let watchFiles = ["01-watch-dial-home.png", "02-watch-ledger.png",
                      "03-watch-projects.png", "04-watch-deep-mode.png"]
    let ink = CGColor(red: 0.96, green: 0.96, blue: 0.95, alpha: 1)
    let dimInk = CGColor(red: 0.62, green: 0.66, blue: 0.70, alpha: 1)
    let watchBorder = CGColor(red: 0.22, green: 0.24, blue: 0.26, alpha: 1)

    for file in watchFiles {
        let baseName = (file as NSString).deletingPathExtension
        guard let sourcePath = resolveSource(file),
              let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: sourcePath) as CFURL, nil),
              let raw = CGImageSourceCreateImageAtIndex(src, 0, nil)
        else {
            print("跳过 watch \(file)：读不到")
            continue
        }
        guard raw.width == watchPixels.w, raw.height == watchPixels.h else {
            print("跳过 watch \(file)：原图 \(raw.width)x\(raw.height)，不是 \(watchPixels.w)x\(watchPixels.h)（--watch-size 与模拟器机型不符）")
            continue
        }
        guard let ctx = CGContext(data: nil, width: Int(canvasW), height: Int(canvasH),
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { print("建 watch 画布失败"); exit(1) }

        let space = CGColorSpaceCreateDeviceRGB()
        if let gradient = CGGradient(colorsSpace: space,
                                     colors: [CGColor(red: 0.043, green: 0.051, blue: 0.059, alpha: 1),
                                              CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1)] as CFArray,
                                     locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: canvasH),
                                   end: CGPoint(x: 0, y: 0), options: [])
        }

        let (eyebrow, title) = watchCopy[baseName] ?? ("DEEPLOG · APPLE WATCH", baseName)
        let eyebrowFont = fittedFont(eyebrow, candidates: fontCandidates(role: "eyebrow", lang: lang),
                                     size: 11, maxWidth: canvasW - 40, minSize: 8)
        let titleFont = fittedFont(title, candidates: fontCandidates(role: "title", lang: lang),
                                   size: 25, maxWidth: canvasW - 32, minSize: 16)
        drawCenteredText(eyebrow, font: eyebrowFont, color: dimInk, top: 20, on: ctx)
        drawCenteredText(title, font: titleFont, color: ink, top: 40, on: ctx)

        // 手表屏最多缩到 300 宽（0.72×），再小就看不清 App 里的 10pt 文案；
        // 高度按画布兜住，换机型（368×448 之类）时不会顶出画布。
        let fitW = (canvasH - 112) * CGFloat(raw.width) / CGFloat(max(1, raw.height))
        let cardW = min(300, canvasW - 32, fitW)
        let cardH = cardW * CGFloat(raw.height) / CGFloat(max(1, raw.width))
        let cardTop: CGFloat = 84
        let rect = CGRect(x: (canvasW - cardW) / 2, y: canvasH - cardTop - cardH,
                          width: cardW, height: cardH)
        let corner = cardW * 46 / 300
        let path = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 22,
                      color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.65))
        ctx.setFillColor(CGColor(red: 0.086, green: 0.094, blue: 0.102, alpha: 1))
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.interpolationQuality = .high
        ctx.draw(raw, in: rect)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setStrokeColor(watchBorder)
        ctx.setLineWidth(1.5)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.restoreGState()

        guard let image = ctx.makeImage() else { print("watch \(file) 出图失败"); continue }
        let prefix = lang == "en" ? "annotated" : "annotated-\(lang)"
        let url = URL(fileURLWithPath: "\(outDir)/watch-\(prefix)-\(file)")
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL,
                                                         UTType.png.identifier as CFString, 1, nil)
        else { print("无法写入 \(url.path)"); continue }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { print("PNG 编码失败"); continue }
        print("生成 watch-\(prefix)-\(file)")
    }
    exit(0)
}

for shot in walkthrough ? walkthroughShots : shots {
    guard let sourcePath = resolveSource(shot.file),
          let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: sourcePath) as CFURL, nil),
          let rawImage = CGImageSourceCreateImageAtIndex(src, 0, nil)
    else {
        print("跳过 \(shot.file)：读不到")
        continue
    }

    guard let ctx = CGContext(data: nil, width: Int(canvasW), height: Int(canvasH),
                              bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { print("建画布失败"); exit(1) }

    // 1. 暖纸白渐变底
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    if let gradient = CGGradient(colorsSpace: colorSpace,
                                 colors: [bgTop, bgBottom] as CFArray,
                                 locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: 0, y: canvasH),
                               end: CGPoint(x: 0, y: 0),
                               options: [])
    }

    // 2. 顶部文案（居中高张力排版）
    let baseName = (shot.file as NSString).deletingPathExtension
    let copyKey = walkthrough ? (walkthroughCopyKey[baseName] ?? baseName) : baseName
    let (eyebrow, title, subtitle) = copy[lang]?[copyKey] ?? copy["en"]?[copyKey] ?? ("DEEPLOG", "Hours, not streaks.", baseName)

    let maxW = canvasW - 140
    let eyebrowFont = fittedFont(eyebrow, candidates: fontCandidates(role: "eyebrow", lang: lang),
                                 size: 28, maxWidth: maxW, minSize: 20)
    let titleFont = fittedFont(title, candidates: fontCandidates(role: "title", lang: lang),
                               size: 112, maxWidth: maxW, minSize: 64)
    let subFont = fittedFont(subtitle, candidates: fontCandidates(role: "sub", lang: lang),
                             size: 42, maxWidth: maxW, minSize: 28)

    drawCenteredText(eyebrow, font: eyebrowFont, color: eyebrowInk, top: 180, on: ctx)
    drawCenteredText(title, font: titleFont, color: titleInk, top: 245, on: ctx)
    drawCenteredText(subtitle, font: subFont, color: subInk, top: 392, on: ctx)

    // 3. 准备渲染图（若指定局部裁切，先从原图精确截取；否则去掉顶部 125px 状态栏使卡片更干净）
    let displayImage: CGImage
    if let cropRect = shot.sourceCropTop,
       let cropped = rawImage.cropping(to: cropRect) {
        displayImage = cropped
    } else {
        let topTrim: CGFloat = 125
        let fullW = CGFloat(rawImage.width)
        let fullH = CGFloat(rawImage.height)
        let trimRect = CGRect(x: 0, y: topTrim, width: fullW,
                              height: max(1, fullH - topTrim - shot.sourceTrimBottom))
        displayImage = rawImage.cropping(to: trimRect) ?? rawImage
    }

    // 4. 计算圆角投影容器尺寸
    let destRect: CGRect
    if let customSize = shot.cardSize {
        let cardX = (canvasW - customSize.width) / 2
        // 局部卡片在下方画布黄金位垂直居中偏上
        let areaTop: CGFloat = 620
        let areaH = canvasH - areaTop - 160
        let cardTop = areaTop + (areaH - customSize.height) / 2
        destRect = CGRect(x: cardX, y: canvasH - cardTop - customSize.height,
                          width: customSize.width, height: customSize.height)
    } else {
        // 完整 App 页面卡片：宽 1020，等比缩放并居于 540..2740 区间
        let targetW: CGFloat = 1020
        let aspect = CGFloat(displayImage.height) / max(1, CGFloat(displayImage.width))
        let maxH: CGFloat = 2160
        var cardW = targetW
        var cardH = cardW * aspect
        if cardH > maxH {
            cardH = maxH
            cardW = cardH / aspect
        }
        let cardX = (canvasW - cardW) / 2
        let cardTop: CGFloat = 550 + (maxH - cardH) / 2
        destRect = CGRect(x: cardX, y: canvasH - cardTop - cardH, width: cardW, height: cardH)
    }

    let cornerRadius: CGFloat = shot.cardSize != nil ? 44 : 68
    let roundedPath = CGPath(roundedRect: destRect,
                             cornerWidth: cornerRadius,
                             cornerHeight: cornerRadius,
                             transform: nil)

    // 柔和外投影
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 64, color: shadowColor)
    ctx.setFillColor(bgTop)
    ctx.addPath(roundedPath)
    ctx.fillPath()
    ctx.restoreGState()

    // 圆角裁剪填充真迹截图
    ctx.saveGState()
    ctx.addPath(roundedPath)
    ctx.clip()
    ctx.draw(displayImage, in: destRect)
    ctx.restoreGState()

    // 1.5pt 暖灰描边增加物理质感
    ctx.saveGState()
    ctx.setStrokeColor(frameBorder)
    ctx.setLineWidth(2.0)
    ctx.addPath(roundedPath)
    ctx.strokePath()
    ctx.restoreGState()

    guard let image = ctx.makeImage() else { print("\(shot.file) 出图失败"); continue }
    let prefix = lang == "en" ? "annotated" : "annotated-\(lang)"
    let url = URL(fileURLWithPath: "\(outDir)/\(prefix)-\(shot.file)")
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,
                                                     UTType.png.identifier as CFString, 1, nil)
    else { print("无法写入 \(url.path)"); continue }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { print("PNG 编码失败"); continue }
    print("生成 \(prefix)-\(shot.file)")
}
