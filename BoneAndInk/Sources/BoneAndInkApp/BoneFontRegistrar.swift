import Foundation
import CoreText

/// Registers bundled ancient-script fonts at runtime so rendering does not depend
/// on UIAppFonts registration timing.
enum BoneFontRegistrar {
    private nonisolated(unsafe) static var didRegister = false

    static func register() {
        guard !didRegister else { return }
        didRegister = true
        for name in ["Oracular", "ShuowenSeal", "BnInkKai"] {
            let url = Bundle.main.url(forResource: name, withExtension: "ttf")
                ?? Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Resources")
            guard let url else { continue }
            var error: Unmanaged<CFError>?
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        }
    }

    static func makeFont(_ name: String, size: CGFloat) -> CTFont? {
        register()
        let font = CTFontCreateWithName(name as CFString, size, nil)
        let ps = CTFontCopyPostScriptName(font) as String
        let family = CTFontCopyFamilyName(font) as String
        guard ps == name || family == name || ps == name + "-Regular" else { return nil }
        return font
    }
}
