import SwiftUI
import BoneAndInkUI

/// 设置 → About 的独立页面。设置页只留一行入口，来源与授权长文不再占主屏。
/// 每条声明都能回指 `Resources/THIRD_PARTY_NOTICES.md` 里的核验记录，没有的就写「没有」。
struct AboutView: View {
    private var versionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "\(short) (\(build))"
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    Image("BrandMark")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.card))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Bone & Ink").font(.title3.weight(.semibold))
                        Text("Chinese characters, decoded").font(.footnote).foregroundStyle(.secondary)
                        Text(versionText).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                Text(bnInkSlogan)
                    .font(.footnote.italic())
                    .foregroundStyle(.secondary)
            }

            Section("What's inside") {
                aboutRow("80 Chinese characters (汉字)", "Nature 15 · Human 15 · Home & Craft 15 · Seasons 15 · Philosophy 20")
                aboutRow("Three stages per character", "Oracle bone → small seal → standard 楷书, each drawn from a real typeface")
                aboutRow("One-time unlock", "No subscription, no account, no sign-in")
                aboutRow("Offline by design", "All 80 characters and every font ship inside the app. No analytics, no third-party trackers — the only network call is the App Store purchase.")
                aboutRow("Ink illustrations", "One generated illustration for every character")
            }

            Section("Where the shapes come from") {
                aboutRow("Oracle bone — Oracular", "Redrawn from Li Zongkun, 甲骨文字编 (Zhonghua shuju, 2012) by the Jingyuan oracle-bone platform. SIL OFL 1.1.")
                aboutRow("Small seal — Kaiyuan Small Seal", "Vector re-tracing of the Chen Changzhi edition of the Shuowen. Checked against it glyph by glyph: 47 of 79 identical outlines, 66 at ≥0.99 tolerant coverage. SIL OFL 1.1.")
                aboutRow("Standard script — LXGW WenKai GB v1.530", "Shaped to China's 通用规范汉字表 (2013); subset to these 80 characters and renamed. SIL OFL 1.1.")
            }

            Section("Where the notes come from") {
                aboutRow("Shuowen Jiezi (121 CE)", "Headword, radical and liushu classification from the shuowen.org dataset (Apache-2.0). 79 of 80 characters have an entry; 朝 has none, so nothing is shown for it.")
                aboutRow("Character mapping", "Simplified ↔ traditional and seal codepoint lookups use OpenCC (Apache-2.0).")
                aboutRow("Oracle-bone captions", "The one-line English image notes are written for this app. No third-party commentary is reproduced.")
            }

            Section("Reading & reference") {
                NavigationLink { NoticesView() } label: { rowLabel("Third-Party Notices", "Full source and license record") }
                NavigationLink { BundleTextView(title: "SIL Open Font License 1.1", resource: "OFL-1.1", ext: "txt") } label: { rowLabel("Font License (OFL 1.1)", "The terms the three typefaces ship under") }
                LinkRow(title: "Privacy Policy", url: "https://www.rocktier.com/privacy")
                LinkRow(title: "Terms of Use", url: "https://www.rocktier.com/terms")
                LinkRow(title: "Rocktier", url: "https://www.rocktier.com")
            }

            Section {
                Text("© 2026 Rocktier · Bone & Ink built by one person.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func aboutRow(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.medium))
            Text(detail).font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }

    private func rowLabel(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

private struct LinkRow: View {
    let title: LocalizedStringKey
    let url: String

    var body: some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// 随包 THIRD_PARTY_NOTICES.md 的行级渲染：只处理标题/列表/引用/表格线，
/// 行内加粗与链接交给 AttributedString 的 markdown 解析。
struct NoticesView: View {
    private struct Line {
        enum Kind { case h1, h2, h3, bullet, quote, rule, mono, plain }
        let kind: Kind
        let text: String
    }

    // String 本身是 Character 集合，`.map(Self.parse)` 会把每个汉字喂给 parse(String)，
    // 编译器直接放弃诊断（build 13 即挂在此处）——整篇一次性解析。
    private let lines: [Line] = Self.parse(AboutResources.load("THIRD_PARTY_NOTICES", ext: "md"))

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    render(line)
                }
            }
            .padding(18)
        }
        .navigationTitle("Third-Party Notices")
        .navigationBarTitleDisplayMode(.inline)
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func render(_ line: Line) -> some View {
        switch line.kind {
        case .rule:
            Divider().padding(.vertical, 4)
        case .h1:
            Text(inline(line.text)).font(.title3.weight(.bold))
        case .h2:
            Text(inline(line.text)).font(.headline).padding(.top, 8)
        case .h3:
            Text(inline(line.text)).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        case .bullet:
            HStack(alignment: .top, spacing: 8) {
                Text("•").foregroundStyle(.secondary)
                Text(inline(line.text)).font(.footnote).fixedSize(horizontal: false, vertical: true)
            }
        case .quote:
            Text(inline(line.text))
                .font(.footnote.italic())
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
        case .mono:
            Text(line.text)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
        case .plain:
            Text(inline(line.text)).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func inline(_ raw: String) -> AttributedString {
        (try? AttributedString(markdown: raw, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(raw)
    }

    private static func parse(_ source: String) -> [Line] {
        var out: [Line] = []
        var inFence = false
        for raw in source.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") {
                inFence.toggle()
                continue
            }
            if inFence {
                if !line.isEmpty { out.append(Line(kind: .mono, text: line)) }
                continue
            }
            if line.isEmpty { continue }
            if line.allSatisfy({ $0 == "-" }) && line.count >= 3 { out.append(Line(kind: .rule, text: line)); continue }
            if line.hasPrefix("### ") { out.append(Line(kind: .h3, text: String(line.dropFirst(4)))); continue }
            if line.hasPrefix("## ") { out.append(Line(kind: .h2, text: String(line.dropFirst(3)))); continue }
            if line.hasPrefix("# ") { out.append(Line(kind: .h1, text: String(line.dropFirst(2)))); continue }
            if line.hasPrefix("> ") { out.append(Line(kind: .quote, text: String(line.dropFirst(2)))); continue }
            if line.hasPrefix("- ") { out.append(Line(kind: .bullet, text: String(line.dropFirst(2)))); continue }
            if line.hasPrefix("|") {
                let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                if cells.joined(separator: " · ").contains("---") { continue }
                out.append(Line(kind: .bullet, text: cells.joined(separator: " · ")))
                continue
            }
            out.append(Line(kind: .plain, text: line))
        }
        return out
    }
}

struct BundleTextView: View {
    let title: LocalizedStringKey
    let resource: String
    let ext: String

    var body: some View {
        ScrollView {
            Text(AboutResources.load(resource, ext: ext))
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private enum AboutResources {
    static func load(_ name: String, ext: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return "Not bundled in this build."
        }
        return text
    }
}
