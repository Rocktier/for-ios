import Foundation
import All2MDData

/// Localization helper. English source strings are the keys in Localizable.xcstrings.
public enum L10n {
    public static func t(_ key: String, _ args: CVarArg...) -> String {
        let format = NSLocalizedString(key, comment: "")
        if args.isEmpty { return format }
        return String(format: format, locale: Locale.current, arguments: args)
    }
}

func mdPurchaseErrorMessage(_ error: Error) -> String {
    if error is MDStoreManager.PurchaseError {
        return L10n.t("Unable to reach the App Store. Please check your connection and try again.")
    }
    return error.localizedDescription
}
