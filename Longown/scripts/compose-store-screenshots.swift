// Longown · 把 CI 跑出的真迹截图合成 App Store 暖纸白宣传图「暖纸白撞色 + 短钩子 + 单层完整特写」宣传图。
//
// 合规边界（App Review Guidelines 2.3.7）：
//   底图是 CI 在模拟器上跑 App 得到的真实截图（或局部完整卡片裁切），像素内容真实可信；
//   暖纸白画布、短钩子标题、投影圆角框属于营销包装，允许。
//
// 布局：1320×2868（6.9"）。暖纸白渐变画布 (#F7F5F0 -> #EEEBE4) -> Eyebrow + 2-4 词短钩子 + 副标题 -> 圆角投影真迹卡片。
//
// 用法：
//   swift scripts/compose-store-screenshots.swift <真迹截图目录> <输出目录> [语言码] [--walkthrough]
// 语言码省略 = en；支持 en / zh-Hans / zh-Hant / ja / ko / de / es / pt-BR / fr / ar。
// --walkthrough = 用 CI 本地化走查产出的 5 张关键页（而非正式 11 张），文件名带语言前缀。

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let canvasW: CGFloat = 1320
let canvasH: CGFloat = 2868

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
        "01-items": ("LONGOWN · ITEMS", "Own less. Value more.", "Every item, cost per day."),
        "02-add-sheet": ("LONGOWN · QUICK ADD", "Log in 10 seconds.", "Photo, price, date. Done."),
        "03-item-detail": ("LONGOWN · DETAIL", "Watch it get cheaper.", "Daily cost falls the longer you keep it."),
        "04-share-single": ("LONGOWN · SHARE", "A card worth keeping.", "Clean poster, no price shaming."),
        "05-share-private": ("LONGOWN · PRIVACY", "Hide the price.", "Share the story, not the receipt."),
        "06-share-tall": ("LONGOWN · STORY", "Made for stories.", "3:4 or 9:16, your call."),
        "07-archived": ("LONGOWN · ARCHIVE", "Let go, keep the value.", "Retired and sold items stay in the story."),
        "08-insights": ("LONGOWN · INSIGHTS", "See the long game.", "Categories, milestones, recovered value."),
        "09-settings": ("LONGOWN · SETTINGS", "Yours, always.", "Eight themes. Private export."),
        "10-paywall": ("LONGOWN PRO", "Buy once. Keep forever.", "Unlimited items, iCloud, CSV export."),
    ],
    "zh-Hans": [
        "01-items": ("LONGOWN · 物品", "少拥有，更珍惜", "每件物品，按天看成本。"),
        "02-add-sheet": ("LONGOWN · 极速录入", "10 秒建好档", "拍照、价格、日期，就好。"),
        "03-item-detail": ("LONGOWN · 详情", "越用越便宜", "持有越久，日均越低。"),
        "04-share-single": ("LONGOWN · 分享", "值得留存的一张卡", "干净海报，不露价格。"),
        "05-share-private": ("LONGOWN · 隐私", "隐藏买入价", "分享故事，不晒小票。"),
        "06-share-tall": ("LONGOWN · 故事", "为故事而生", "3:4 或 9:16，随你选。"),
        "07-archived": ("LONGOWN · 归档", "放手，价值仍在", "退役与售出，也留在故事里。"),
        "08-insights": ("LONGOWN · 洞察", "看见长期主义", "分类、里程碑、回收价值。"),
        "09-settings": ("LONGOWN · 设置", "始终属于你", "八套主题，私密导出。"),
        "10-paywall": ("LONGOWN PRO", "一次买断，永久拥有", "无限物品、iCloud、CSV 导出。"),
    ],
    "zh-Hant": [
        "01-items": ("LONGOWN · 物品", "少擁有，更珍惜", "每件物品，按天看成本。"),
        "02-add-sheet": ("LONGOWN · 極速錄入", "10 秒建好檔", "拍照、價格、日期，就好。"),
        "03-item-detail": ("LONGOWN · 詳情", "越用越便宜", "持有越久，日均越低。"),
        "04-share-single": ("LONGOWN · 分享", "值得留存的卡片", "乾淨海報，不露價格。"),
        "05-share-private": ("LONGOWN · 隱私", "隱藏買入價", "分享故事，不曬收據。"),
        "06-share-tall": ("LONGOWN · 故事", "為故事而生", "3:4 或 9:16，隨你選。"),
        "07-archived": ("LONGOWN · 歸檔", "放手，價值仍在", "退役與售出，也留在故事裡。"),
        "08-insights": ("LONGOWN · 洞察", "看見長期主義", "分類、里程碑、回收價值。"),
        "09-settings": ("LONGOWN · 設定", "始終屬於你", "八套主題，私密匯出。"),
        "10-paywall": ("LONGOWN PRO", "一次買斷，永久擁有", "無限物品、iCloud、CSV 匯出。"),
    ],
    "ja": [
        "01-items": ("LONGOWN · アイテム", "少なく、長く", "すべての品物を1日単位で。"),
        "02-add-sheet": ("LONGOWN · クイック登録", "10秒で記録", "写真・価格・日付だけ。"),
        "03-item-detail": ("LONGOWN · 詳細", "使うほど安く", "持ち続けるほど日額が下がる。"),
        "04-share-single": ("LONGOWN · シェア", "残したくなる一枚", "価格を出さないきれいな海报。"),
        "05-share-private": ("LONGOWN · プライバシー", "価格を隠す", "ストーリーを共有、領収書は見せない。"),
        "06-share-tall": ("LONGOWN · ストーリー", "ストーリー向け", "3:4 か 9:16、好きな方を。"),
        "07-archived": ("LONGOWN · アーカイブ", "手放しても価値は残る", "退役・売却も記録に残る。"),
        "08-insights": ("LONGOWN · インサイト", "長期を見る", "カテゴリ、節目、回収額。"),
        "09-settings": ("LONGOWN · 設定", "ずっとあなたのもの", "8テーマ、プライベート書き出し。"),
        "10-paywall": ("LONGOWN PRO", "一度きり、ずっと", "無制限・iCloud・CSV書き出し。"),
    ],
    "ko": [
        "01-items": ("LONGOWN · 항목", "덜 소유하고 더 가치있게", "모든 물건을 하루 단위로."),
        "02-add-sheet": ("LONGOWN · 빠른 등록", "10초면 충분", "사진, 가격, 날짜. 끝."),
        "03-item-detail": ("LONGOWN · 상세", "쓸수록 저렴하게", "오래 가질수록 일일 비용은 내려갑니다."),
        "04-share-single": ("LONGOWN · 공유", "간직하고 싶은 카드", "가격을 숨긴 깔끔한 포스터."),
        "05-share-private": ("LONGOWN · 프라이버시", "가격 숨기기", "이야기만 공유, 영수증은 비공개."),
        "06-share-tall": ("LONGOWN · 스토리", "스토리에 딱 맞게", "3:4 또는 9:16, 선택은 당신."),
        "07-archived": ("LONGOWN · 보관", "놓아도 가치는 남습니다", "퇴역과 판매도 기록에 남습니다."),
        "08-insights": ("LONGOWN · 인사이트", "장기적인 흐름", "카테고리, 이정표, 회수 금액."),
        "09-settings": ("LONGOWN · 설정", "언제나 당신의 것", "8가지 테마, 비공개 내보내기."),
        "10-paywall": ("LONGOWN PRO", "한 번 구매, 영구 소장", "무제한 항목, iCloud, CSV 내보내기."),
    ],
    "de": [
        "01-items": ("LONGOWN · GEGENSTÄNDE", "Weniger besitzen. Mehr schätzen.", "Jeder Gegenstand, Kosten pro Tag."),
        "02-add-sheet": ("LONGOWN · SCHNELL ERFASSEN", "In 10 Sekunden erfasst.", "Foto, Preis, Datum. Fertig."),
        "03-item-detail": ("LONGOWN · DETAIL", "Es wird günstiger.", "Je länger Sie behalten, desto tiefer der Tagessatz."),
        "04-share-single": ("LONGOWN · TEILEN", "Eine Karte zum Behalten.", "Sauberes Poster, ohne Preis."),
        "05-share-private": ("LONGOWN · PRIVATSPHÄRE", "Preis verbergen.", "Geschichte teilen, nicht den Beleg."),
        "06-share-tall": ("LONGOWN · STORY", "Für Stories gemacht.", "3:4 oder 9:16, Sie entscheiden."),
        "07-archived": ("LONGOWN · ARCHIV", "Loslassen, Wert bleibt.", "Ausgediente und verkaufte Dinge bleiben."),
        "08-insights": ("LONGOWN · EINBLICKE", "Das große Ganze.", "Kategorien, Meilensteine, Erlös."),
        "09-settings": ("LONGOWN · EINSTELLUNGEN", "Immer Ihre.", "Acht Designs, privater Export."),
        "10-paywall": ("LONGOWN PRO", "Einmal zahlen. Für immer.", "Unbegrenzt, iCloud, CSV-Export."),
    ],
    "es": [
        "01-items": ("LONGOWN · ARTÍCULOS", "Menos cosas, más valor.", "Cada artículo, coste por día."),
        "02-add-sheet": ("LONGOWN · AÑADIR RÁPIDO", "Listo en 10 segundos.", "Foto, precio, fecha. Hecho."),
        "03-item-detail": ("LONGOWN · DETALLE", "Cada día cuesta menos.", "Cuanto más lo guardas, más baja el coste diario."),
        "04-share-single": ("LONGOWN · COMPARTIR", "Una tarjeta para guardar.", "Póster limpio, sin precios."),
        "05-share-private": ("LONGOWN · PRIVACIDAD", "Oculta el precio.", "Comparte la historia, no el recibo."),
        "06-share-tall": ("LONGOWN · HISTORIA", "Hecho para historias.", "3:4 o 9:16, tú eliges."),
        "07-archived": ("LONGOWN · ARCHIVO", "Suéltalo, el valor queda.", "Retirados y vendidos siguen en la historia."),
        "08-insights": ("LONGOWN · ANÁLISIS", "Mira a largo plazo.", "Categorías, hitos, valor recuperado."),
        "09-settings": ("LONGOWN · AJUSTES", "Siempre tuyo.", "Ocho temas, exportación privada."),
        "10-paywall": ("LONGOWN PRO", "Paga una vez. Para siempre.", "Ilimitado, iCloud, exportación CSV."),
    ],
    "pt-BR": [
        "01-items": ("LONGOWN · ITENS", "Menos coisas, mais valor.", "Cada item, custo por dia."),
        "02-add-sheet": ("LONGOWN · ADICIONAR RÁPIDO", "Pronto em 10 segundos.", "Foto, preço, data. Pronto."),
        "03-item-detail": ("LONGOWN · DETALHE", "Custa menos a cada dia.", "Quanto mais você guarda, menor o custo diário."),
        "04-share-single": ("LONGOWN · COMPARTILHAR", "Um cartão para guardar.", "Cartaz limpo, sem preço."),
        "05-share-private": ("LONGOWN · PRIVACIDADE", "Oculte o preço.", "Compartilhe a história, não o recibo."),
        "06-share-tall": ("LONGOWN · STORY", "Feito para stories.", "3:4 ou 9:16, você escolhe."),
        "07-archived": ("LONGOWN · ARQUIVO", "Solte, o valor fica.", "Aposentados e vendidos continuam na história."),
        "08-insights": ("LONGOWN · ANÁLISES", "Veja o longo prazo.", "Categorias, marcos, valor recuperado."),
        "09-settings": ("LONGOWN · AJUSTES", "Sempre seu.", "Oito temas, exportação privada."),
        "10-paywall": ("LONGOWN PRO", "Pague uma vez. Para sempre.", "Ilimitado, iCloud, exportação CSV."),
    ],
    "fr": [
        "01-items": ("LONGOWN · OBJETS", "Moins d'objets, plus de valeur.", "Chaque objet, coût par jour."),
        "02-add-sheet": ("LONGOWN · AJOUT RAPIDE", "Ajouté en 10 secondes.", "Photo, prix, date. C'est tout."),
        "03-item-detail": ("LONGOWN · DÉTAIL", "Il coûte moins chaque jour.", "Plus vous le gardez, plus le coût quotidien baisse."),
        "04-share-single": ("LONGOWN · PARTAGER", "Une carte à garder.", "Affiche nette, sans prix."),
        "05-share-private": ("LONGOWN · CONFIDENTIALITÉ", "Masquez le prix.", "Partagez l'histoire, pas le reçu."),
        "06-share-tall": ("LONGOWN · STORY", "Fait pour les stories.", "3:4 ou 9:16, à vous de choisir."),
        "07-archived": ("LONGOWN · ARCHIVE", "Lâchez, la valeur reste.", "Retirés et vendus restent dans l'histoire."),
        "08-insights": ("LONGOWN · ANALYSES", "Voyez le long terme.", "Catégories, jalons, valeur récupérée."),
        "09-settings": ("LONGOWN · RÉGLAGES", "Toujours le vôtre.", "Huit thèmes, export privé."),
        "10-paywall": ("LONGOWN PRO", "Achat unique. À vie.", "Illimité, iCloud, export CSV."),
    ],
    "ar": [
        "01-items": ("LONGOWN · العناصر", "أقل ممتلكات، أكثر قيمة", "كل شيء بتكلفة يومية."),
        "02-add-sheet": ("LONGOWN · إضافة سريعة", "أضف في 10 ثوانٍ", "صورة، سعر، تاريخ. تم."),
        "03-item-detail": ("LONGOWN · التفاصيل", "يصبح أرخص كل يوم", "كلما احتفظت به أكثر، انخفضت التكلفة اليومية."),
        "04-share-single": ("LONGOWN · مشاركة", "بطاقة تستحق الحفظ", "ملصق نظيف بلا سعر."),
        "05-share-private": ("LONGOWN · الخصوصية", "أخفِ السعر", "شارك القصة لا الإيصال."),
        "06-share-tall": ("LONGOWN · ستوري", "مصنوع للقصص", "3:4 أو 9:16، اختر ما تريد."),
        "07-archived": ("LONGOWN · الأرشيف", "اتركه، تبقى القيمة", "المتقاعد والمباع يبقى في القصة."),
        "08-insights": ("LONGOWN · رؤى", "انظر للمدى الطويل", "فئات، محطات، قيمة مستردة."),
        "09-settings": ("LONGOWN · الإعدادات", "دائمًا لك", "ثمانية ثيمات، تصدير خاص."),
        "10-paywall": ("LONGOWN PRO", "ادفع مرة واحدة. للأبد", "عناصر غير محدودة، iCloud، تصدير CSV."),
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
}

let shots: [ShotSpec] = [
    ShotSpec(file: "01-items.png"),
    ShotSpec(file: "02-add-sheet.png"),
    ShotSpec(file: "03-item-detail.png"),
    ShotSpec(file: "04-share-single.png"),
    ShotSpec(file: "05-share-private.png"),
    ShotSpec(file: "06-share-tall.png"),
    ShotSpec(file: "07-archived.png"),
    ShotSpec(file: "08-insights.png"),
    ShotSpec(file: "09-settings.png"),
    ShotSpec(file: "10-paywall.png"),
]

let walkthroughCopyKey: [String: String] = [
    "01-items": "01-items",
    "03-item-detail": "03-item-detail",
    "07-archived": "07-archived",
    "08-insights": "08-insights",
    "09-settings": "09-settings",
]
let walkthroughShots: [ShotSpec] = [
    ShotSpec(file: "01-items.png"),
    ShotSpec(file: "03-item-detail.png"),
    ShotSpec(file: "07-archived.png"),
    ShotSpec(file: "08-insights.png"),
    ShotSpec(file: "09-settings.png"),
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
    let (eyebrow, title, subtitle) = copy[lang]?[copyKey] ?? copy["en"]?[copyKey] ?? ("LONGOWN", "Cost per day.", baseName)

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
        let trimRect = CGRect(x: 0, y: topTrim, width: fullW, height: max(1, fullH - topTrim))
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
