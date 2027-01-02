import AppKit
import Foundation

// Renders the demo-video subtitle overlays and static cards with AppKit text
// (Homebrew's regular ffmpeg formula ships without drawtext). Usage:
//   swift render_demo_graphics.swift <outdir> <app-icon.png>

let W: CGFloat = 1080
let H: CGFloat = 1920

func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let BG = color(0xF0F3F5)
let INK = color(0x16202B)
let STEEL = color(0x2B5B9E)
let WHITE = color(0xFFFFFF)
let HAIR = color(0xDCE2E8)
let SOFT = color(0xE8EEF6)
let MUTED = color(0x44505E)
let BAR = color(0x101318, alpha: 0.86)

func font(_ name: String, _ size: CGFloat) -> NSFont {
    NSFont(name: name, size: size) ?? NSFont.boldSystemFont(ofSize: size)
}

let ARIAL_BOLD = "Arial-BoldMT"
let COURIER_BOLD = "CourierNewPS-BoldMT"

struct Canvas {
    let rep: NSBitmapImageRep
    let ctx: NSGraphicsContext

    init() {
        rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        rep.size = NSSize(width: W, height: H)
        ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: W, height: H).fill(using: .copy)
    }

    // Top-left-origin rect helper matching the ffmpeg canvas coordinates.
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        NSRect(x: x, y: H - y - h, width: w, height: h)
    }

    func fillRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: NSColor) {
        c.setFill()
        rect(x, y, w, h).fill()
    }

    func strokeRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: NSColor, width: CGFloat) {
        let path = NSBezierPath(rect: rect(x, y, w, h).insetBy(dx: width / 2, dy: width / 2))
        path.lineWidth = width
        c.setStroke()
        path.stroke()
    }

    func text(_ s: String, size: CGFloat, color: NSColor, x: CGFloat, y: CGFloat, font name: String, center: Bool) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font(name, size),
            .foregroundColor: color,
        ]
        let str = s as NSString
        let sz = str.size(withAttributes: attrs)
        let px = center ? (W - sz.width) / 2 : x
        str.draw(at: NSPoint(x: px, y: H - y - sz.height), withAttributes: attrs)
    }

    func save(_ path: String) {
        NSGraphicsContext.restoreGraphicsState()
        guard let data = rep.representation(using: .png, properties: [:]) else {
            fatalError("png encode failed for \(path)")
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
        } catch {
            fatalError("write failed for \(path): \(error)")
        }
        print("[graphics] wrote \(path)")
    }
}

func drawSubtitle(_ c: Canvas, key: String) {
    if key == "s2" {
        c.fillRect(80, 1712, 920, 168, BAR)
        c.text("Scrub names & amounts on-device", size: 46, color: WHITE, x: 0, y: 1738, font: ARIAL_BOLD, center: true)
        c.text("→ [PERSON_1]", size: 46, color: WHITE, x: 0, y: 1799, font: ARIAL_BOLD, center: true)
        return
    }
    if key == "s5" {
        c.fillRect(80, 1712, 920, 168, BAR)
        c.text("Paste the AI reply back —", size: 46, color: WHITE, x: 0, y: 1738, font: ARIAL_BOLD, center: true)
        c.text("Unmask in 1 tap.", size: 46, color: WHITE, x: 0, y: 1799, font: ARIAL_BOLD, center: true)
        return
    }
    let single: String
    switch key {
    case "s1a", "s1b": single = "A contract PDF. Zero cloud."
    case "s3": single = "Nothing sensitive left your phone."
    case "s4": single = "AI replies using placeholders only."
    case "s6": single = "Real names back, instantly, locally."
    default: single = ""
    }
    c.fillRect(80, 1750, 920, 104, BAR)
    c.text(single, size: 46, color: WHITE, x: 0, y: 1779, font: ARIAL_BOLD, center: true)
}

func renderOverlay(key: String, outDir: String) {
    let c = Canvas()
    c.strokeRect(171, 71, 738, 1602, HAIR, width: 2)
    drawSubtitle(c, key: key)
    c.save("\(outDir)/overlay-\(key).png")
}

func renderS4Card(outDir: String) {
    let c = Canvas()
    c.fillRect(0, 0, W, H, BG)
    c.text("STEP 3 · PASTE TO ANY AI", size: 36, color: STEEL, x: 96, y: 300, font: ARIAL_BOLD, center: false)
    c.text("Paste to any AI", size: 92, color: INK, x: 96, y: 352, font: ARIAL_BOLD, center: false)
    c.fillRect(96, 556, 888, 660, WHITE)
    c.strokeRect(96, 556, 888, 660, HAIR, width: 3)
    c.text("AI REPLY", size: 34, color: STEEL, x: 144, y: 604, font: ARIAL_BOLD, center: false)
    c.text("Review summary", size: 54, color: INK, x: 144, y: 664, font: ARIAL_BOLD, center: false)
    c.text("Please confirm the parties,", size: 38, color: INK, x: 144, y: 772, font: COURIER_BOLD, center: false)
    c.text("contacts and payment terms:", size: 38, color: INK, x: 144, y: 830, font: COURIER_BOLD, center: false)
    let monoSize: CGFloat = 42
    let chips: [(String, CGFloat, CGFloat)] = [
        ("[PERSON_1]", 144, 928), ("[COMPANY_1]", 484, 928),
        ("[AMOUNT_1]", 144, 1048), ("[EMAIL_1]", 484, 1048),
    ]
    for (label, x, y) in chips {
        let w = CGFloat((Double(label.count) * 0.6 * Double(monoSize)).rounded()) + 64
        c.fillRect(x, y, w, 88, SOFT)
        c.strokeRect(x, y, w, 88, STEEL, width: 2)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font(COURIER_BOLD, monoSize),
            .foregroundColor: STEEL,
        ]
        let str = label as NSString
        let sz = str.size(withAttributes: attrs)
        str.draw(at: NSPoint(x: x + (w - sz.width) / 2, y: H - y - 88 + (88 - sz.height) / 2), withAttributes: attrs)
    }
    c.text("Simulated reply — placeholders only", size: 36, color: MUTED, x: 0, y: 1300, font: ARIAL_BOLD, center: true)
    drawSubtitle(c, key: "s4")
    c.save("\(outDir)/s4-card.png")
}

func renderS7Card(iconPath: String, outDir: String) {
    let c = Canvas()
    c.fillRect(0, 0, W, H, BG)
    guard let icon = NSImage(contentsOfFile: iconPath) else {
        fatalError("cannot load icon at \(iconPath)")
    }
    icon.draw(in: c.rect(440, 440, 240, 240), from: .zero, operation: .sourceOver, fraction: 1.0)
    c.strokeRect(440, 440, 240, 240, HAIR, width: 2)
    c.text("md4ai", size: 128, color: INK, x: 0, y: 750, font: ARIAL_BOLD, center: true)
    c.fillRect(480, 944, 120, 8, STEEL)
    c.text("Offline PDF & Office → Markdown", size: 52, color: INK, x: 0, y: 1000, font: ARIAL_BOLD, center: true)
    c.text("One-time $9.99 · No subscription · No account", size: 40, color: STEEL, x: 0, y: 1170, font: ARIAL_BOLD, center: true)
    c.fillRect(160, 1310, 760, 110, INK)
    c.text("apps.apple.com/app/id6852696109", size: 42, color: WHITE, x: 0, y: 1344, font: ARIAL_BOLD, center: true)
    c.save("\(outDir)/s7-card.png")
}

let args = CommandLine.arguments
guard args.count == 3 else {
    print("usage: render_demo_graphics.swift <outdir> <app-icon.png>")
    exit(2)
}
let outDir = args[1]
let iconPath = args[2]
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
for key in ["s1a", "s1b", "s2", "s3", "s5", "s6"] {
    renderOverlay(key: key, outDir: outDir)
}
renderS4Card(outDir: outDir)
renderS7Card(iconPath: iconPath, outDir: outDir)
