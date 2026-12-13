import Foundation

/// App → Widget handoff. The extension decodes this value; it never opens CloudKit.
public enum WidgetSnapshotStore {
    private static let key = "longown.widget.snapshot"
    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: LongownAppGroup.id)
    }

    public static func write(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: key)
    }

    public static func read() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
