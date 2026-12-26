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
        // Color.clear takes exactly the size the parent proposes. A bare
        // `.scaledToFill()` image reports its aspect-filled size instead, which
        // is wider than the card for panorama photos and pushes the whole row
        // past the screen edge on a 375pt iPhone. Putting the image in an
        // overlay keeps layout width honest; clipped trims the overflow.
        Color.clear
            .overlay {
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
            .clipped()
    }
}

/// 景点没有对应实拍时的区域底图：从包里按三镇（或吃喝类）取一张，
/// 替掉 PlacesView 横滑卡和地图预览 sheet 里那个灰框。
///
/// 刻意保留低饱和 + hairline：它代表的是这片城区的氛围，不是这个景点的长相，
/// 做得太像实拍反而是在骗人。素材缺位时整块不画，调用方自己回落。
struct PlaceCoverFallback: View {
    let district: String
    var category: String?

    private var assetName: String {
        if let category, ["food-street", "market", "restaurant"].contains(category) {
            return "rw-hero-food"
        }
        switch district {
        case "Jiang'an", "Jianghan", "Hankou": return "rw-passport-hankou"
        case "Hanyang": return "rw-passport-hanyang"
        case "Wuchang", "Hongshan": return "rw-passport-wuchang"
        default: return "rw-sunset-skyline"
        }
    }

    var body: some View {
        // Same layout-honesty fix as `BundledArticleImage`: `Color.clear` takes
        // exactly the proposed size, an aspect-filled image inside it can no
        // longer report a wider size and push the card past the screen edge.
        Color.clear
            .overlay {
                ZStack {
                    DesignSystem.surfaceMuted
                    // 素材没打进包时只留色块：Image("不存在的名字") 会往控制台刷警告，
                    // 而且在某些尺寸下画成一条撕裂的占位。
                    if Self.exists(assetName) {
                        Image(assetName)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .saturation(0.5)
                    }
                }
            }
            .clipped()
            .overlay(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                    .stroke(DesignSystem.hairline, lineWidth: 0.5)
            )
            .accessibilityHidden(true)
    }

    private static func exists(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIImage(named: name) != nil
        #elseif canImport(AppKit)
        return Bundle.main.image(forResource: NSImage.Name(name)) != nil
        #else
        return false
        #endif
    }
}
