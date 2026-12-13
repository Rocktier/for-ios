import Foundation
import UserNotifications

/// Deep Mode 到点提醒（本地通知）。
///
/// 存在的理由：到点只有前台触觉，手机放一边练琴的用户根本不知道时间到了，
/// 只能自己盯表——这违背「不打扰但不缺位」的定位。
/// 权限在**第一次进 Deep Mode 之前**请求（由配置 sheet 触发），不在 App 启动时弹。
@MainActor
final class DeepModeNotifier {
    /// 固定标识：全局同时最多一个 Deep Mode，单条即可，重排时先撤旧的。
    private let identifier = "deeplog.deepmode.deadline"
    private let center = UNUserNotificationCenter.current()

    /// 首次进 Deep Mode 前调用：拿到权限（或确认已被拒）后返回是否可发通知。
    /// 被拒不是错误——只是没有提醒，计时与记录照常。
    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound])
            } catch {
                return false
            }
        @unknown default:
            return false
        }
    }

    /// 在承诺结束时刻提醒。过期时刻（已在过去）直接跳过，避免立刻炸一条通知。
    func schedule(projectTitle: String, minutes: Int, at date: Date) async {
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }
        guard await requestAuthorizationIfNeeded() else { return }

        let content = UNMutableNotificationContent()
        // 通知正文不是 SwiftUI，UNMutableNotificationContent 收的是 String，必须显式查表。
        // 扩展/主 App 两份 bundle 都有同一份 Localizable.xcstrings。
        content.title = String(localized: "Deep Mode complete")
        content.body = String(localized: "\(minutes) min on \(projectTitle). Logged to your record.")
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: trigger
        )
        // 通知失败不影响计时主功能（提醒是增强，不是依赖）
        try? await center.add(request)
    }

    /// 结束 / 丢弃 / 暂停时撤掉待发通知，避免练完又补一条。
    func cancel() {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
}
