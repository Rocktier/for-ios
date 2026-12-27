import Foundation
import CoreLocation

/// 旅客个人通关资料（100% 本地 UserDefaults，零网络零账号，忠实展示用户粘贴的中文酒店地址与过敏源）。
struct TravelerProfile: Codable, Equatable, Sendable {
    var hotelNameZh: String = ""
    var hotelAddressZh: String = ""
    var hotelNameEn: String = ""
    var roomNote: String = ""
    var customAllergyZh: String = ""
    var customAllergyEn: String = ""
    var emergencyContactNote: String = ""

    var hasHotel: Bool {
        !hotelNameZh.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !hotelAddressZh.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !hotelNameEn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasCustomAllergy: Bool {
        !customAllergyZh.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !customAllergyEn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 供 `TaxiCardView` 一键「Back to Hotel」复用，绝不编造地址，仅忠实透传用户输入。
    var hotelTaxiPlace: Place? {
        guard hasHotel else { return nil }
        let zh = hotelNameZh.trimmingCharacters(in: .whitespacesAndNewlines)
        let en = hotelNameEn.trimmingCharacters(in: .whitespacesAndNewlines)
        let addrZh = hotelAddressZh.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayEn = en.isEmpty ? "My Hotel" : en
        let displayZh = zh.isEmpty ? nil : zh
        let addressLine = addrZh.isEmpty ? (zh.isEmpty ? displayEn : zh) : addrZh
        return Place(
            id: "traveler-hotel",
            name: displayEn,
            nameZh: displayZh,
            category: "hotel",
            district: "Wuhan",
            tags: [],
            coordinate: nil,
            address: addressLine,
            hours: nil,
            ticket: nil,
            metro: roomNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : roomNote.trimmingCharacters(in: .whitespacesAndNewlines),
            timeNeeded: nil,
            paymentMethods: [],
            englishFriendly: nil,
            localTips: nil,
            post: nil,
            updatedAt: Date(timeIntervalSince1970: 0),
            cityId: "wuhan",
            media: nil
        )
    }
}

@MainActor
final class TravelerCardStore: ObservableObject {
    static let shared = TravelerCardStore()

    @Published var profile: TravelerProfile

    private let defaults: UserDefaults
    private let storageKey: String

    init(defaults: UserDefaults = .standard, storageKey: String = "realwuhan.traveler.profile.v1") {
        self.defaults = defaults
        self.storageKey = storageKey
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(TravelerProfile.self, from: data) {
            self.profile = decoded
        } else {
            self.profile = TravelerProfile()
        }
    }

    func save(_ updated: TravelerProfile) {
        profile = updated
        if let data = try? JSONEncoder().encode(updated) {
            defaults.set(data, forKey: storageKey)
        }
    }

    func clear() {
        save(TravelerProfile())
    }
}

/// 离线大圆航向与三镇跨江纯几何工具（无网络依赖）。
enum OfflineBearing {
    /// 计算从 `from` 指向 `to` 的真北航向角（0° = 正北，顺时针 0..<360°）。
    static func bearingDegrees(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude * .pi / 180.0
        let lat2 = to.latitude * .pi / 180.0
        let dLon = (to.longitude - from.longitude) * .pi / 180.0
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let raw = atan2(y, x) * 180.0 / .pi
        let normalized = raw.truncatingRemainder(dividingBy: 360.0)
        return normalized >= 0 ? normalized : normalized + 360.0
    }

    /// 相对机头旋转角（[-180, 180]），0° 表示手机正对目标方向。
    static func relativeAngle(bearing: Double, heading: Double) -> Double {
        var delta = (bearing - heading).truncatingRemainder(dividingBy: 360.0)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return delta
    }

    /// 8 方位缩写（N / NE / E / SE / S / SW / W / NW）。
    static func cardinalDirection(for degrees: Double) -> String {
        let dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let normalized = ((degrees.truncatingRemainder(dividingBy: 360.0)) + 360.0).truncatingRemainder(dividingBy: 360.0)
        let index = Int((normalized + 22.5) / 45.0) % 8
        return dirs[index]
    }

    /// 直线距离（米）与步行估时（分钟，按 4.5 km/h = 75 m/min）。
    static func straightLineMeters(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: from.latitude, longitude: from.longitude)
            .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))
    }

    static func walkingMinutes(meters: Double) -> Int {
        max(1, Int((meters / 75.0).rounded()))
    }

    /// 前后两站是否跨越长江/汉江（不同三镇区域）。
    static func crossesRiver(from: Place, to: Place) -> Bool {
        from.wuhanRegion != to.wuhanRegion
    }
}
