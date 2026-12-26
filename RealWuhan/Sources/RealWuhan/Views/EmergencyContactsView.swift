import SwiftUI

struct EmergencyContact: Identifiable {
    let id: String
    let name: String
    let phone: String
    let address: String
    let icon: String
    /// Hospitals carry a Chinese name and address so the driver card can be
    /// held up at the window. Declared last with defaults so every existing
    /// contact literal keeps compiling; kept in Swift (not places.json).
    var nameZh: String? = nil
    var addressZh: String? = nil

    /// 号码里一个数字都没有时 `URL(string: "tel:")` 返回 nil。调用方一律走这里，
    /// 别在视图里强解包——数据补全过程中一个空 phone 就会把整屏打崩。
    var dialURL: URL? {
        let digits = phone.filter { $0.isNumber }
        guard !digits.isEmpty else { return nil }
        return URL(string: "tel:\(digits)")
    }

    /// A lightweight `Place` fixture for `TaxiCardView`; only contacts that
    /// have a Chinese name expose one, so the taxi button never opens a card
    /// with an untranslated label for a driver.
    var taxiPlace: Place? {
        guard let nameZh, !nameZh.isEmpty else { return nil }
        return Place(
            id: "emergency-\(id)",
            name: name,
            nameZh: nameZh,
            category: "hospital",
            district: "Wuhan",
            tags: [],
            coordinate: nil,
            address: addressZh ?? address,
            hours: nil,
            ticket: nil,
            metro: nil,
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

let EmergencyContacts: [EmergencyContact] = [
    EmergencyContact(id: "police", name: "Police", phone: "110", address: "Emergency only", icon: "shield.fill"),
    EmergencyContact(id: "ambulance", name: "Ambulance", phone: "120", address: "Emergency medical", icon: "cross.case.fill"),
    EmergencyContact(id: "fire", name: "Fire Department", phone: "119", address: "Fire & rescue", icon: "flame.fill"),
    // 122 是交通事故报警（在现场报事故、叫交警走这条）；12308 是外交部全球
    // 领事保护与服务应急热线，外国游客丢护照、被拘、重大事故都打这个；
    // 12345 是市政府一站式热线，旅游纠纷、失物、价格欺诈归它接。
    EmergencyContact(id: "traffic", name: "Traffic Accident", phone: "122", address: "Traffic police — accidents on the road", icon: "car.fill"),
    EmergencyContact(id: "consular", name: "Consular Protection", phone: "12308", address: "24h help line for overseas visitors — lost passport, serious trouble", icon: "globe.europe.africa.fill"),
    EmergencyContact(id: "city", name: "City Services", phone: "12345", address: "Government & tourist complaints — scams, overcharging, lost property", icon: "building.columns.fill"),
    EmergencyContact(id: "wuhan-central", name: "Wuhan Central Hospital", phone: "027-82211555", address: "39 Shengli St, Jiang'an District", icon: "building.2.fill", nameZh: "武汉市中心医院", addressZh: "江岸区胜利街39号"),
    EmergencyContact(id: "tongji", name: "Tongji Hospital", phone: "027-83663666", address: "1095 Jiefang Ave, Qiaokou District", icon: "building.2.fill", nameZh: "同济医院", addressZh: "硚口区解放大道1095号"),
    EmergencyContact(id: "zhongnan", name: "Zhongnan Hospital", phone: "027-67812999", address: "169 Donghu Rd, Wuchang District", icon: "building.2.fill", nameZh: "武汉大学中南医院", addressZh: "武昌区东湖路169号"),
    EmergencyContact(id: "us-consulate", name: "US Embassy Beijing", phone: "010-8531-3000", address: "Wuhan consulate suspended — call Beijing for consular help", icon: "building.columns.fill"),
    EmergencyContact(id: "uk-consulate", name: "UK Consulate Wuhan", phone: "027-82701234", address: "66 Yanjiang Ave, Jiang'an District", icon: "building.columns.fill"),
    EmergencyContact(id: "france-consulate", name: "France Consulate Wuhan", phone: "027-65797900", address: "Xinhua Road, Jianghan District", icon: "building.columns.fill"),
    EmergencyContact(id: "pharmacy-chain", name: "Lianhua Pharmacy (24h)", phone: "027-82831234", address: "Multiple locations", icon: "pill.fill"),
]

struct EmergencyContactsView: View {
    @Environment(\.openURL) private var openURL
    @State private var network = NetworkStatus.shared
    @State private var showingOfflineAlert = false
    @State private var taxiPlace: Place?

    private static let offlineDialMessage = "Dialing needs a cellular connection — turn Airplane Mode off first."

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Emergency Contacts")

            // 飞行模式实测时这一屏最容易被误会成「App 坏了」：点了号码拨不出去。
            // 一句话把责任说清楚，别让用户去猜是软件问题。
            Label("Dialing needs a cellular connection — turn Airplane Mode off first.", systemImage: "antenna.radiowaves.left.and.right.slash")
                .font(DesignSystem.Typeface.caption2)
                .foregroundStyle(DesignSystem.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 2)

            VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                ForEach(EmergencyContacts) { contact in
                    HStack(spacing: DesignSystem.Space.xs) {
                        Button {
                            dial(contact)
                        } label: {
                            HStack(spacing: DesignSystem.Space.md) {
                                Image(systemName: contact.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(contactIconColor(contact.id))
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(contact.name)
                                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                        .foregroundStyle(DesignSystem.textPrimary)
                                    if let nameZh = contact.nameZh {
                                        Text(nameZh)
                                            .font(DesignSystem.Typeface.caption.weight(.medium))
                                            .foregroundStyle(DesignSystem.textSecondary)
                                    }
                                    Text(contact.address)
                                        .font(DesignSystem.Typeface.caption2)
                                        .foregroundStyle(DesignSystem.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if let addressZh = contact.addressZh {
                                        Text(addressZh)
                                            .font(DesignSystem.Typeface.caption2)
                                            .foregroundStyle(DesignSystem.textTertiary)
                                    }
                                }
                                Spacer(minLength: 4)
                                Text(contact.phone)
                                    .font(DesignSystem.Typeface.caption.weight(.semibold))
                                    .foregroundStyle(DesignSystem.warmRed)
                                Image(systemName: "phone.fill")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.warmRed)
                            }
                            .padding(.vertical, 8)
                            .padding(.leading, DesignSystem.Space.md)
                            .padding(.trailing, 4)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("emergencyDial.\(contact.id)")

                        if let place = contact.taxiPlace {
                            Button {
                                Haptic.selection()
                                taxiPlace = place
                            } label: {
                                VStack(spacing: 2) {
                                    Image(systemName: "car.fill")
                                        .font(.subheadline)
                                    Text("Taxi")
                                        .font(DesignSystem.Typeface.caption2.weight(.semibold))
                                }
                                .foregroundStyle(DesignSystem.accent)
                                .frame(width: 52, height: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel("Open taxi card for \(contact.name)")
                            .accessibilityIdentifier("emergencyTaxi.\(contact.id)")
                            .padding(.trailing, DesignSystem.Space.xs)
                        }
                    }
                    .background(DesignSystem.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                }
            }
        }
        .fullScreenCover(item: $taxiPlace) { place in
            TaxiCardView(place: place)
        }
        .alert("Offline", isPresented: $showingOfflineAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(Self.offlineDialMessage)
        }
    }

    /// `tel:` fails silently in Airplane Mode; intercept with the existing
    /// network monitor so the traveller gets an explanation instead of a dead
    /// button. No networking is added.
    private func dial(_ contact: EmergencyContact) {
        guard let url = contact.dialURL else { return }
        guard !network.isOffline else {
            showingOfflineAlert = true
            return
        }
        openURL(url)
    }

    static func contactIconColor(_ id: String) -> Color {
        switch id {
        case "police", "ambulance", "fire": return DesignSystem.warmRed
        case "wuhan-central", "tongji", "zhongnan": return DesignSystem.warmAmber
        case "pharmacy-chain": return DesignSystem.warmGreen
        case _ where id.hasSuffix("consulate"): return DesignSystem.river
        default: return DesignSystem.accent
        }
    }

    private func contactIconColor(_ id: String) -> Color {
        Self.contactIconColor(id)
    }
}