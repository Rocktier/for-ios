import Foundation
import LongownCore
#if canImport(UserNotifications)
import UserNotifications
#endif

/// 本地静默里程碑提醒规划器（严守三零原则：100% 离线，绝不强弹系统权限，仅在用户开启后预排 ≤16 条通知）
public struct MilestoneReminderPlan: Equatable, Sendable, Identifiable {
    public let id: String
    public let itemID: UUID
    public let itemName: String
    public let fireDate: Date
    public let title: String
    public let body: String
    public let deepLink: String

    public init(
        id: String,
        itemID: UUID,
        itemName: String,
        fireDate: Date,
        title: String,
        body: String,
        deepLink: String
    ) {
        self.id = id
        self.itemID = itemID
        self.itemName = itemName
        self.fireDate = fireDate
        self.title = title
        self.body = body
        self.deepLink = deepLink
    }
}

public enum MilestoneNotificationScheduler {
    public static let maxScheduledCount = 16
    public static let horizonDays = 60
    public static let enabledDefaultsKey = "longown.notifications.enabled"

    /// 纯函数规划未来 60 天内最多 16 条高价值本地提醒：
    /// 1. 跌破下一关键成本门槛（$10/$5/$2/$1）
    /// 2. 满 365 / 1000 天纪念日
    /// 3. 保修到期前 30 天
    /// 4. 7 天冷静期观察单到期
    public static func plan(
        for items: [OwnedItem],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [MilestoneReminderPlan] {
        let horizon = calendar.date(byAdding: .day, value: horizonDays, to: now) ?? now
        var plans: [MilestoneReminderPlan] = []

        for item in items where item.id != SampleCatalog.proItemID {
            // 观察单 7 天冷静期提醒
            if item.status == .considering, let until = item.coolingOffUntil, until > now, until <= horizon {
                plans.append(
                    MilestoneReminderPlan(
                        id: "cooling-\(item.id.uuidString)",
                        itemID: item.id,
                        itemName: item.name,
                        fireDate: morningTime(on: until, calendar: calendar),
                        title: item.name,
                        body: "7-day cooling-off finished — still worth owning?",
                        deepLink: "longown://watchlist/\(item.id.uuidString)"
                    )
                )
                continue
            }

            guard item.status == .active else { continue }

            // 1. 跌破下一里程碑
            if item.trackingMode == .perDay {
                let progress = MilestoneEngine.progress(for: item, at: now, calendar: calendar)
                if let next = progress.nextThreshold,
                   let days = progress.daysToNext,
                   days >= 1,
                   days <= horizonDays,
                   let date = calendar.date(byAdding: .day, value: days, to: now) {
                    let badge = CurrencyFormat.string(next, code: item.currencyCode)
                    plans.append(
                        MilestoneReminderPlan(
                            id: "milestone-\(item.id.uuidString)-\(Int(next * 100))",
                            itemID: item.id,
                            itemName: item.name,
                            fireDate: morningTime(on: date, calendar: calendar),
                            title: "\(item.name) crossed \(badge)/day",
                            body: "Tap to view your milestone pass.",
                            deepLink: "longown://milestone/\(item.id.uuidString)/\(badge)"
                        )
                    )
                }
            }

            // 2. 365 / 1000 天周年纪念
            let currentDays = OwnershipEngine.daysHeld(of: item, at: now, calendar: calendar)
            for anniversary in [365, 1000] where anniversary > currentDays && anniversary - currentDays <= horizonDays {
                if let date = calendar.date(byAdding: .day, value: anniversary - currentDays, to: now) {
                    plans.append(
                        MilestoneReminderPlan(
                            id: "anniversary-\(item.id.uuidString)-\(anniversary)",
                            itemID: item.id,
                            itemName: item.name,
                            fireDate: morningTime(on: date, calendar: calendar),
                            title: "\(item.name) · Day \(anniversary)",
                            body: "Owned \(anniversary) days — tap to stamp your milestone.",
                            deepLink: "longown://milestone/\(item.id.uuidString)/day-\(anniversary)"
                        )
                    )
                }
            }

            // 3. 保修到期前 30 天提醒
            if let warranty = item.warrantyExpiresAt,
               let warnDate = calendar.date(byAdding: .day, value: -30, to: warranty),
               warnDate > now,
               warnDate <= horizon {
                plans.append(
                    MilestoneReminderPlan(
                        id: "warranty-\(item.id.uuidString)",
                        itemID: item.id,
                        itemName: item.name,
                        fireDate: morningTime(on: warnDate, calendar: calendar),
                        title: "\(item.name) warranty ends in 30 days",
                        body: "Check serial number and receipt before coverage expires.",
                        deepLink: "longown://item/\(item.id.uuidString)"
                    )
                )
            }

            // 4. 周期保养到期提醒（锚点 = 最近一次保养事件，否则购买日）
            if let interval = item.maintenanceIntervalDays, interval > 0 {
                let anchor = item.events
                    .filter { $0.kind == .maintenance || $0.kind == .care }
                    .map(\.date)
                    .max() ?? item.purchasedAt
                var due = calendar.date(byAdding: .day, value: interval, to: anchor) ?? anchor
                // An overdue cycle must roll forward to the next future occurrence;
                // otherwise an old due date silently disables reminders forever.
                var rolls = 0
                while due <= now, rolls < 10_000 {
                    guard let next = calendar.date(byAdding: .day, value: interval, to: due) else { break }
                    due = next
                    rolls += 1
                }
                if due > now,
                   due <= horizon {
                    plans.append(
                        MilestoneReminderPlan(
                            id: "maintenance-\(item.id.uuidString)-\(Int(due.timeIntervalSince1970))",
                            itemID: item.id,
                            itemName: item.name,
                            fireDate: morningTime(on: due, calendar: calendar),
                            title: "\(item.name) maintenance due",
                            body: "Time for scheduled care — tap to log it.",
                            deepLink: "longown://item/\(item.id.uuidString)"
                        )
                    )
                }
            }
        }

        return plans
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(maxScheduledCount)
            .map { $0 }
    }

    private static func morningTime(on date: Date, calendar: Calendar) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: date)
        comps.hour = 9
        comps.minute = 0
        return calendar.date(from: comps) ?? date
    }

    #if canImport(UserNotifications) && os(iOS)
    public static func sync(items: [OwnedItem], enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard enabled else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }
        let plans = plan(for: items)
        let calendar = Calendar.current
        for item in plans {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            content.userInfo = ["deepLink": item.deepLink, "itemID": item.itemID.uuidString]
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let req = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
            try? await center.add(req)
        }
    }
    #endif
}
