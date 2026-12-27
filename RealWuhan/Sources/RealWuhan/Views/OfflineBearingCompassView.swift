import SwiftUI
import CoreLocation

/// 离线磁力计方位罗盘（Zero-Network Bearing Compass）：
/// 仅依赖手机 GPS 与磁力计，无网络即可指向地标方位与直线距离；
/// 无磁力计或模拟器环境优雅退化为静态方位与距离胶囊（如 `NW · 850 m`），绝不卡死。
struct OfflineBearingCompassView: View {
    let place: Place
    @ObservedObject var locationService: LocationService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var didPulseAligned = false

    private var metrics: (meters: Double, bearing: Double, cardinal: String)? {
        guard let user = locationService.userLocation,
              let coord = place.coordinate else { return nil }
        let target = CLLocationCoordinate2D(latitude: coord.latitude, longitude: coord.longitude)
        let meters = OfflineBearing.straightLineMeters(from: user.coordinate, to: target)
        let bearing = OfflineBearing.bearingDegrees(from: user.coordinate, to: target)
        let cardinal = OfflineBearing.cardinalDirection(for: bearing)
        return (meters, bearing, cardinal)
    }

    private var relativeAngle: Double? {
        guard let metrics, let heading = locationService.headingDegrees else { return nil }
        return OfflineBearing.relativeAngle(bearing: metrics.bearing, heading: heading)
    }

    private var isAligned: Bool {
        guard let relativeAngle else { return false }
        return abs(relativeAngle) <= 15.0
    }

    var body: some View {
        if let metrics {
            HStack(spacing: DesignSystem.Space.sm) {
                ZStack {
                    Circle()
                        .fill(isAligned ? DesignSystem.river.opacity(0.18) : DesignSystem.surfaceMuted)
                    Circle()
                        .strokeBorder(isAligned ? DesignSystem.river : DesignSystem.hairline, lineWidth: 1)
                    Image(systemName: relativeAngle == nil ? "location.north.line.fill" : "location.north.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isAligned ? DesignSystem.river : DesignSystem.accent)
                        .rotationEffect(.degrees(relativeAngle ?? metrics.bearing))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: relativeAngle ?? metrics.bearing)
                }
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("\(metrics.cardinal) · \(UnitFormatter.distance(meters: metrics.meters))")
                            .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(isAligned ? DesignSystem.river : DesignSystem.textPrimary)
                        if isAligned {
                            Text("Straight ahead")
                                .font(DesignSystem.Typeface.caption2.weight(.semibold))
                                .foregroundStyle(DesignSystem.river)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(DesignSystem.riverSoft))
                        }
                    }
                    Text("Offline bearing · ~\(OfflineBearing.walkingMinutes(meters: metrics.meters)) min walk (straight line)")
                        .font(DesignSystem.Typeface.caption2)
                        .foregroundStyle(DesignSystem.textTertiary)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .padding(DesignSystem.Space.sm)
            .nothingCard(cornerRadius: DesignSystem.Radius.md)
            .onChange(of: isAligned) { _, aligned in
                if aligned && !didPulseAligned {
                    didPulseAligned = true
                    Haptic.selection()
                } else if !aligned {
                    didPulseAligned = false
                }
            }
            .accessibilityIdentifier("place.bearingCompass")
        }
    }
}
