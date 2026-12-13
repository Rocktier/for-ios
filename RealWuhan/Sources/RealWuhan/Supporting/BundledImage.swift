import SwiftUI

#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
typealias PlatformImage = NSImage
#endif

/// Loads article photography that ships inside the app bundle.
///
/// XcodeGen flattens `content/` into individual bundle resources, so a stored
/// path such as `images/<slug>-img-1.webp` may land at the bundle root. Every
/// lookup therefore tries the full path first and falls back to the file name.
enum BundledImageStore {
    private static let cache: NSCache<NSString, PlatformImage> = {
        let cache = NSCache<NSString, PlatformImage>()
        cache.countLimit = 40
        return cache
    }()

    static func url(for path: String) -> URL? {
        let trimmed = path.hasPrefix("/") ? String(path.dropFirst()) : path
        if let direct = Bundle.main.url(forResource: trimmed, withExtension: nil) {
            return direct
        }

        let leaf = (trimmed as NSString).lastPathComponent
        let name = (leaf as NSString).deletingPathExtension
        let ext = (leaf as NSString).pathExtension.isEmpty ? "webp" : (leaf as NSString).pathExtension

        return Bundle.main.url(forResource: name, withExtension: ext)
            ?? Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "images")
    }

    static func image(for path: String?) -> PlatformImage? {
        guard let path, !path.isEmpty else { return nil }
        let key = path as NSString
        if let cached = cache.object(forKey: key) { return cached }

        guard let url = url(for: path) else { return nil }
        #if canImport(UIKit)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        #else
        guard let image = NSImage(contentsOf: url) else { return nil }
        #endif
        cache.setObject(image, forKey: key)
        return image
    }
}

/// A bundled photograph with an optional caption. Falls back to a quiet
/// placeholder only when the file is genuinely missing, so a content bug is
/// visible instead of silently rendering an empty box.
struct BundledArticleImage: View {
    let path: String?
    var alt: String?
    var cornerRadius: CGFloat = DesignSystem.Radius.md

    var body: some View {
        if let image = BundledImageStore.image(for: path) {
            #if canImport(UIKit)
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
            #else
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
            #endif
        } else {
            ZStack {
                DesignSystem.surfaceMuted
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
        }
    }
}
