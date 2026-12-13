import SwiftUI
import UIKit
import WidgetKit
import XCTest

import DeeplogData
import DeeplogUI
@testable import DeeplogApp

/// 三尺寸桌面组件的渲染兜底。
///
/// 没有真机就装不了组件，但组件视图本身是纯 SwiftUI——`ImageRenderer` 能直接
/// 把 `WidgetEntryView` 按小/中/大三种画布渲成 PNG。这验的是**布局**：
/// 三种尺寸下都能出图、不是空白、关键区块都在画面内；
/// 验不了的是桌面合成效果（圆角裁切、深浅色壁纸、iOS 的尺寸微调）。
///
/// 视图之所以从扩展 target 搬到 `Sources/DeeplogShared`，就是为了让 App target
/// 也编译同一份代码，单元测试才能 `@testable import DeeplogApp` 拿到它。
final class WidgetLayoutRenderTests: XCTestCase {

    /// 画布尺寸取 Apple 文档里的桌面组件标称值（pt）。
    private let canvases: [(family: WidgetFamily, name: String, size: CGSize)] = [
        (.systemSmall, "small", CGSize(width: 170, height: 170)),
        (.systemMedium, "medium", CGSize(width: 364, height: 170)),
        (.systemLarge, "large", CGSize(width: 364, height: 382)),
    ]

    @MainActor
    func testAllFamiliesRender() throws {
        for canvas in canvases {
            let image = try render(family: canvas.family, size: canvas.size)

            XCTAssertEqual(
                image.size.width, canvas.size.width, accuracy: 1,
                "\(canvas.name) 宽度不对"
            )
            XCTAssertEqual(
                image.size.height, canvas.size.height, accuracy: 1,
                "\(canvas.name) 高度不对"
            )

            let png = try XCTUnwrap(image.pngData(), "\(canvas.name) 转 PNG 失败")
            // 空白画布压缩后只有几百字节；有色块和文字就该上千。
            // 阈值取 3KB：不是精确判据，只用来抓「整片透明」这类硬失败。
            XCTAssertGreaterThan(
                png.count, 3_000,
                "\(canvas.name) 出图过小（\(png.count) 字节），大概率是空白"
            )

            // 字节数挡不住「字和背景一个颜色」：那种图有色块有圆环，照样十几 KB，
            // 但人眼什么都读不出来——这个坑真踩过（白字压白底，CI 一直是绿的）。
            // 实测：修好后四张 0.82–1.00，白字白底 0.22–0.22，取 0.25 分界。
            //
            // **这条断言有明确的盲区**：只要图里有任何一处高对比，跨度就够了。
            // 白字白底那版的中号图因为有黑字 Start 按钮，跨度量到 0.985，
            // 照样逃过判据。所以它只防「整片同色」，不防「局部清楚、主体不可读」。
            // 真正的兜底是出图之后人看一眼——CI 已经把图存成 artifact 了。
            let spread = try luminanceSpread(image)
            XCTAssertGreaterThan(
                spread, 0.25,
                "\(canvas.name) 明暗跨度只有 \(String(format: "%.2f", spread))，文字可能和背景同色"
            )

            let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
            attachment.name = "widget-\(canvas.name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    /// 空数据态也要能出图——新用户装上组件时看到的就是它。
    @MainActor
    func testEmptyStateRenders() throws {
        let image = try render(family: .systemMedium, size: CGSize(width: 364, height: 170), snapshot: nil)
        let png = try XCTUnwrap(image.pngData())
        XCTAssertGreaterThan(png.count, 3_000, "空数据态出图过小")

        let spread = try luminanceSpread(image)
        XCTAssertGreaterThan(
            spread, 0.25,
            "空数据态明暗跨度只有 \(String(format: "%.2f", spread))，文字可能和背景同色"
        )

        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = "widget-medium-empty"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - StandBy（Card 5）

    /// 床头横放：系统**不给**容器背景（`showsWidgetContainerBackground == false`），
    /// 组件直接铺在黑底上，人躺在那儿三步之外看。
    ///
    /// 这也正是最容易翻车的地方：`showsContainerBackground` 为假时若还照桌面那套
    /// 上底色画圆角，宿主的黑底上就多一块突兀的方砖。所以这里垫纯黑而不是主题
    /// `background`——底色该由宿主给，组件自己画了就会在四角露出来。
    @MainActor
    func testStandByWidgetLeavesBackdropToHost() throws {
        let size = CGSize(width: 364, height: 170)
        let image = try renderStandBy(size: size)
        try assertCanvas(image, size: size, name: "standby")

        let map = try luminanceMap(image)
        XCTAssertGreaterThan(
            map.spread, 0.25,
            "standby 明暗跨度只有 \(String(format: "%.2f", map.spread))，白字可能没压在黑底上"
        )

        // 1. 四角必须干净：画了底色就会在这里露馅。
        for (name, x, y) in [
            ("左上", 0.0, 0.0), ("右上", 0.9, 0.0),
            ("左下", 0.0, 0.9), ("右下", 0.9, 0.9),
        ] {
            let ratio = inkRatio(in: map, xRange: x...(x + 0.1), yRange: y...(y + 0.1))
            XCTAssertLessThan(
                ratio, 0.02,
                "standby \(name)角有 \(String(format: "%.1f%%", ratio * 100)) 墨迹，组件自己画了底色"
            )
        }

        // 2. 居中：`52pt` 的今日小时数独占一行，重心该落在中线上。
        //    早先数字与单位挤同一行（`HStack` 整体居中），数字被推到中线左边约 40pt，
        //    这条断言照样过（整组是居中的）——是把渲染图拉下来看了一眼才发现的，
        //    所以「断言通过」不等于「看着对」，图必须有人看。
        let centroid = inkCentroidX(in: map)
        XCTAssertEqual(
            centroid, 0.5, accuracy: 0.06,
            "standby 墨迹重心在 \(String(format: "%.2f", centroid))，内容没居中"
        )

        let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
        attachment.name = "widget-standby"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// `.accented` 渲染模式：系统把白与强调色重映射，透明度差被压缩。
    /// `StandByView` 在这条路上把次级文字的不透明度提到 0.8、主次改由字号与字重撑住，
    /// 仍需渲得出来、读得出。
    ///
    /// **注意这张图证明不了 accented 的真实观感**：vibrancy 是宿主合成阶段做的，
    /// `ImageRenderer` 只画我们给的色值，所以 `widget-standby-accented.png`
    /// 与 `widget-standby.png` 几乎一样。这里能证明的只有「那条分支跑得通、布局没塌」。
    @MainActor
    func testStandByAccentedModeStillRenders() throws {
        let size = CGSize(width: 364, height: 170)
        let image = try renderStandBy(size: size, renderingMode: .accented)
        try assertCanvas(image, size: size, name: "standby-accented")

        let map = try luminanceMap(image)
        XCTAssertGreaterThan(
            map.spread, 0.25,
            "standby-accented 明暗跨度只有 \(String(format: "%.2f", map.spread))"
        )

        let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
        attachment.name = "widget-standby-accented"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - 锁屏卡片（Card 5）

    /// 锁屏 Live Activity 的会话卡片。
    ///
    /// `ActivityViewContext` 只有扩展进程里造得出来，测试拿不到；但真正画图的
    /// `SessionGlanceView` 收的是纯值（`SessionGlance` + 一个 `Text`），所以能直接渲。
    /// 验的是排布：左侧图标+标题组、右侧计时，计时不能被挤出画布。
    @MainActor
    func testLockScreenGlanceKeepsTimerOnTrailingEdge() throws {
        let size = CGSize(width: 364, height: 92)
        let glance = SessionGlance(
            projectTitle: "Piano",
            focus: "Scales in C major",
            isDeepMode: true,
            plannedMinutes: 50
        )
        let image = try renderGlance(glance: glance, layout: .lockScreen, size: size)
        try assertCanvas(image, size: size, name: "lockscreen")

        let map = try luminanceMap(image)
        XCTAssertGreaterThan(
            map.spread, 0.25,
            "lockscreen 明暗跨度只有 \(String(format: "%.2f", map.spread))，文字可能和背景同色"
        )

        // 左边：图标 + 项目名 + focus + 状态行，得有墨。
        XCTAssertGreaterThan(
            inkRatio(in: map, xRange: 0.02...0.45), 0.01,
            "lockscreen 左半没有墨迹，标题组没画出来"
        )
        // 右边：计时。挤出去或被裁掉时这片区域是空的——正是要抓的失败。
        XCTAssertGreaterThan(
            inkRatio(in: map, xRange: 0.68...0.98), 0.01,
            "lockscreen 右侧没有墨迹，计时被挤出画布或被裁掉"
        )

        let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
        attachment.name = "widget-lockscreen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// StandBy 下的 Live Activity：同一份 `SessionGlance`，换成 `.standby` 排布。
    /// 数字放大到 64pt 居中，标题与状态行降为上下两行——床头只看一眼，不看细节。
    @MainActor
    func testStandByGlanceCentersTheBigNumber() throws {
        let size = CGSize(width: 364, height: 170)
        let glance = SessionGlance(
            projectTitle: "Piano",
            focus: nil,
            isDeepMode: true,
            plannedMinutes: 50
        )
        let image = try renderGlance(glance: glance, layout: .standby, size: size)
        try assertCanvas(image, size: size, name: "glance-standby")

        let map = try luminanceMap(image)
        XCTAssertGreaterThan(
            map.spread, 0.25,
            "glance-standby 明暗跨度只有 \(String(format: "%.2f", map.spread))"
        )

        let centroid = inkCentroidX(in: map)
        XCTAssertEqual(
            centroid, 0.5, accuracy: 0.06,
            "glance-standby 墨迹重心在 \(String(format: "%.2f", centroid))，大数字没居中"
        )

        let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
        attachment.name = "widget-glance-standby"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - 原地动作按钮（Card 3）

    /// 中号 / 大号的 Start / Pause 现在是 `Button(intent:)`：点了在桌面原地执行，
    /// 不用先打开 App。渲染图要证明两件事——按钮仍在**右上角**（没被新布局挤走），
    /// 且运行态与空闲态各画各的字。
    ///
    /// 判据用「与背景的对比」而不是绝对亮度：主题可能是深底白字，也可能是米白底，
    /// 绝对阈值只在深色主题下成立（`inkThreshold` 只用于明确铺黑底的 StandBy 用例）。
    @MainActor
    func testActionChipSitsInTopTrailingCorner() throws {
        let medium = CGSize(width: 364, height: 170)
        let large = CGSize(width: 364, height: 382)
        let idle = WidgetSnapshot(
            projectTitle: "Piano",
            projectHours: 52.4,
            targetHours: 100,
            todayHours: 0,
            isRunning: false
        )
        let cases: [(name: String, family: WidgetFamily, size: CGSize, snapshot: WidgetSnapshot)] = [
            ("medium-running", .systemMedium, medium, .preview),
            ("medium-idle", .systemMedium, medium, idle),
            ("large-running", .systemLarge, large, .preview),
            ("large-idle", .systemLarge, large, idle),
        ]

        for item in cases {
            let image = try render(family: item.family, size: item.size, snapshot: item.snapshot)
            let map = try luminanceMap(image)
            let background = backgroundLuminance(in: map)
            // 胶囊贴着内容区右边、落在顶部那一行：中号画布矮，占比更大
            let yRange: ClosedRange<Double> = item.family == .systemMedium ? 0...0.32 : 0...0.14
            let ratio = contrastRatio(
                in: map, xRange: 0.66...1.0, yRange: yRange, against: background
            )
            XCTAssertGreaterThan(
                ratio, 0.06,
                "\(item.name) 右上角只有 \(String(format: "%.1f%%", ratio * 100)) 对比像素，动作按钮没画出来"
            )
        }
    }

    /// 尺寸 / 非空白这两条共用闸门。
    @MainActor
    private func assertCanvas(_ image: UIImage, size: CGSize, name: String) throws {
        XCTAssertEqual(image.size.width, size.width, accuracy: 1, "\(name) 宽度不对")
        XCTAssertEqual(image.size.height, size.height, accuracy: 1, "\(name) 高度不对")
        let png = try XCTUnwrap(image.pngData(), "\(name) 转 PNG 失败")
        XCTAssertGreaterThan(png.count, 3_000, "\(name) 出图过小（\(png.count) 字节），大概率是空白")
    }

    /// 桌面宿主替组件做的两件事，脱离宿主必须自己补上，否则出图是假象。
    ///
    /// 1. **背景色**：组件靠 `.containerBackground(for: .widget)` 上色，那个修饰符
    ///    只在真实宿主里生效。默认主题是 midnight（深底 + 近白字），早先这里垫
    ///    纯白，等于白字压白底——三张图几乎全白，只在 CI 日志里看着「字节数够大」。
    ///    现在垫主题自己的 `background`，与组件内部的解析结果同源。
    /// 2. **默认内边距**：iOS 17 起宿主会给 widget 内容加一层默认 content margins
    ///    （约 16pt）。没有它，文字会顶到边界甚至被裁掉半行，看着像布局溢出，
    ///    其实真机上不会。补上 16pt 才对得上真机。
    ///
    /// 两件事都是「宿主行为」，不是组件的逻辑，所以放在测试里模拟，不动生产代码。
    private static let hostContentMargin: CGFloat = 16

    @MainActor
    private func render(
        family: WidgetFamily,
        size: CGSize,
        snapshot: WidgetSnapshot? = .preview
    ) throws -> UIImage {
        let theme = WidgetTheme.resolved(for: .light)

        let content = WidgetEntryView(
            entry: SimpleEntry(date: Date(), snapshot: snapshot),
            familyOverride: family,
            schemeOverride: theme.appearance == .dark ? .dark : .light
        )
            .padding(Self.hostContentMargin)
            .frame(width: size.width, height: size.height)
            .background(theme.background)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return try XCTUnwrap(renderer.uiImage, "\(family) 渲染返回 nil")
    }

    /// StandBy 出图：**不垫主题底色、不加 16pt 内边距**。
    ///
    /// 桌面那套 `render` 是替宿主补「背景 + 内边距」，因为桌面宿主会给。
    /// StandBy 恰好相反：它剥掉容器背景，组件该自己占满画布，
    /// 所以这里只铺一层纯黑当床头背景，其余交给组件。
    @MainActor
    private func renderStandBy(
        size: CGSize,
        snapshot: WidgetSnapshot? = .preview,
        renderingMode: WidgetRenderingMode? = nil
    ) throws -> UIImage {
        let content = WidgetEntryView(
            entry: SimpleEntry(date: Date(), snapshot: snapshot),
            familyOverride: .systemMedium,
            schemeOverride: .dark,
            showsContainerBackgroundOverride: false,
            renderingModeOverride: renderingMode
        )
            .frame(width: size.width, height: size.height)
            .background(Color.black)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return try XCTUnwrap(renderer.uiImage, "standby 渲染返回 nil")
    }

    /// 锁屏 / StandBy 的会话卡片出图。
    ///
    /// 主题写死 `Theme.midnight` 而不是走 `WidgetTheme.resolved`：后者读 App Group
    /// 里的用户选择，测试就会随「上一次手工点过的主题」变色，断言跟着飘。
    /// StandBy 与锁屏卡片本来就只有深色一种观感，取默认深色主题即是真机样子。
    @MainActor
    private func renderGlance(
        glance: SessionGlance,
        layout: GlanceLayout,
        size: CGSize
    ) throws -> UIImage {
        let content = SessionGlanceView(
            glance: glance,
            // 生产路径给 `Text(timerInterval:)` 逐秒自走；这里给静态值——布局才是要验的，
            // 走秒逻辑在 TimerFlowTests 里另测。
            timeText: Text("12:34"),
            theme: Theme.midnight,
            layout: layout
        )
            .frame(width: size.width, height: size.height)
            .background(Color.black)
            .environment(\.colorScheme, .dark)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return try XCTUnwrap(renderer.uiImage, "\(layout) 渲染返回 nil")
    }

    /// 采样整张图的亮度跨度（最亮 − 最暗，0…1）。
    ///
    /// 按宽高比缩到最长边 320 再统计。**不能缩太狠**：空数据态只有一个小图标
    /// 和一行小字，压到 64×64 时图标只剩三四个像素，颜色被周围背景平均掉，
    /// 量出来 0.32 而被判成「同色」——那是采样精度不足，不是对比度不足。
    ///
    /// 阈值 0.25 的分界：白字压白底那种假图跨度只有 0.02–0.19，
    /// 内容稀疏但正常的空态约 0.5，两边都不挨着。
    @MainActor
    private func luminanceSpread(_ image: UIImage) throws -> Double {
        try luminanceMap(image).spread
    }

    /// 采样后的亮度图（Rec. 709 加权，0…1），最长边压到 320。
    ///
    /// 之所以留整张图而不只留跨度：`spread` 只知道「图里有没有对比」，
    /// 一旦要判「内容在不在中间」「计时在不在右边」，就得按坐标取像素。
    /// 缩放上限统一 320，理由同上面的采样精度说明。
    private struct LuminanceMap {
        var values: [Double]
        var width: Int
        var height: Int

        var spread: Double { (values.max() ?? 0) - (values.min() ?? 0) }
    }

    @MainActor
    private func luminanceMap(_ image: UIImage) throws -> LuminanceMap {
        let cgImage = try XCTUnwrap(image.cgImage, "取不到 CGImage")
        let sourceWidth = Double(cgImage.width)
        let sourceHeight = Double(cgImage.height)
        let scale = min(1, 320 / max(sourceWidth, sourceHeight))
        let width = max(1, Int(sourceWidth * scale))
        let height = max(1, Int(sourceHeight * scale))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        XCTAssertTrue(drawn, "建 CGContext 失败")

        var values = [Double](repeating: 0, count: width * height)
        for index in 0..<(width * height) {
            let base = index * 4
            let red = Double(pixels[base]) / 255
            let green = Double(pixels[base + 1]) / 255
            let blue = Double(pixels[base + 2]) / 255
            values[index] = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        }
        return LuminanceMap(values: values, width: width, height: height)
    }

    /// 「墨迹」阈值：黑底上亮度超过 0.30 算画了东西。
    /// 默认深色主题里最暗的可见元素（白 60% 的次级文字叠黑 ≈ 0.60）远高于此，
    /// 而空画布是 0。
    private static let inkThreshold = 0.30

    /// 指定区域的墨迹占比。`xRange` / `yRange` 用归一化 0…1，跟着画布尺寸走，
    /// 不写死像素，换画布不必重算。
    @MainActor
    private func inkRatio(
        in map: LuminanceMap,
        xRange: ClosedRange<Double>,
        yRange: ClosedRange<Double> = 0...1
    ) -> Double {
        let x0 = max(0, Int(xRange.lowerBound * Double(map.width)))
        let x1 = min(map.width, Int(xRange.upperBound * Double(map.width)))
        let y0 = max(0, Int(yRange.lowerBound * Double(map.height)))
        let y1 = min(map.height, Int(yRange.upperBound * Double(map.height)))
        guard x1 > x0, y1 > y0 else { return 0 }

        var ink = 0
        for y in y0..<y1 {
            for x in x0..<x1 where map.values[y * map.width + x] > Self.inkThreshold {
                ink += 1
            }
        }
        return Double(ink) / Double((x1 - x0) * (y1 - y0))
    }

    /// 墨迹的横向重心（0…1，0.5 = 画布中线）。
    ///
    /// 用重心而不是「最左/最右墨迹」判居中：SwiftUI 的居中是一行一行算的，
    /// 三行内容各自居中时整体重心必然贴中线，而某一行短一截也不会把它带偏。
    @MainActor
    private func inkCentroidX(in map: LuminanceMap) -> Double {
        var weighted = 0.0
        var weight = 0.0
        for y in 0..<map.height {
            for x in 0..<map.width {
                let luminance = map.values[y * map.width + x]
                guard luminance > Self.inkThreshold else { continue }
                weighted += Double(x) * luminance
                weight += luminance
            }
        }
        guard weight > 0 else { return -1 }
        return weighted / weight / Double(map.width - 1)
    }

    /// 画布背景亮度：左上角 3% 方块的平均值。
    /// 那里永远是组件的 16pt 内容边距，不会压到字——用一个已知点当基准，
    /// 比「取全图众数」省事且不受色块影响。
    @MainActor
    private func backgroundLuminance(in map: LuminanceMap) -> Double {
        let width = max(1, Int(Double(map.width) * 0.03))
        let height = max(1, Int(Double(map.height) * 0.03))
        var sum = 0.0
        for y in 0..<height {
            for x in 0..<width {
                sum += map.values[y * map.width + x]
            }
        }
        return sum / Double(width * height)
    }

    /// 与背景亮度差超过 0.2 的像素占比。深浅两种主题都适用——
    /// `inkRatio` 的绝对阈值只在铺了黑底的场合成立。
    @MainActor
    private func contrastRatio(
        in map: LuminanceMap,
        xRange: ClosedRange<Double>,
        yRange: ClosedRange<Double>,
        against background: Double
    ) -> Double {
        let x0 = max(0, Int(xRange.lowerBound * Double(map.width)))
        let x1 = min(map.width, Int(xRange.upperBound * Double(map.width)))
        let y0 = max(0, Int(yRange.lowerBound * Double(map.height)))
        let y1 = min(map.height, Int(yRange.upperBound * Double(map.height)))
        guard x1 > x0, y1 > y0 else { return 0 }

        var hits = 0
        for y in y0..<y1 {
            for x in x0..<x1 where abs(map.values[y * map.width + x] - background) > 0.2 {
                hits += 1
            }
        }
        return Double(hits) / Double((x1 - x0) * (y1 - y0))
    }
}
