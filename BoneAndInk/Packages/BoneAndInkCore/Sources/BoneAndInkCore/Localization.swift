import Foundation

/// 跨平台取本地化文案：Apple 平台读主 bundle 的 String Catalog；
/// Linux 上运行 SwiftPM 测试时没有 xcstrings 资源，回退为英文 key。
public func bnLocalized(_ key: String) -> String {
    #if canImport(ObjectiveC)
    return NSLocalizedString(key, comment: "")
    #else
    return key
    #endif
}

public func bnLocalizedFormat(_ key: String, _ arguments: CVarArg...) -> String {
    #if canImport(ObjectiveC)
    let format = NSLocalizedString(key, comment: "")
    #else
    let format = key
    #endif
    guard !arguments.isEmpty else { return format }
    return String(format: format, arguments: arguments)
}
