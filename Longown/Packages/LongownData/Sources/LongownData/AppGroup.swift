import Foundation

/// Single source of truth for the App Group shared by App and Widget.
public enum LongownAppGroup {
    public static let id = "group.com.rocktier.longown"
    public static let containerURL = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: id
    )
}
