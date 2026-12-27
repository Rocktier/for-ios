import Foundation
import NaturalLanguage
import All2MDCore

/// 基于 Apple 原生 NaturalLanguage.NLTagger 的 100% 离线人名与组织名抽取器（零第三方依赖、零网络）
enum PlatformNER {
    static let extract: PrivacyRedactor.NERExtractor = { text in
        guard text.count >= 3 else { return [] }
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace, .joinNames]
        let allowed: Set<NLTag> = [.personalName, .organizationName]
        var results: [(text: String, category: RedactionCategory)] = []

        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .nameType,
            options: options
        ) { tag, tokenRange in
            guard let tag, allowed.contains(tag) else { return true }
            let raw = String(text[tokenRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard raw.count >= 2 else { return true }
            switch tag {
            case .personalName:
                results.append((raw, .person))
            case .organizationName:
                results.append((raw, .organization))
            default:
                break
            }
            return true
        }
        return results
    }
}
