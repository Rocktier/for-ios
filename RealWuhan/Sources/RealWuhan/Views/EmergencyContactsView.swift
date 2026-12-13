import SwiftUI

struct EmergencyContact: Identifiable {
    let id: String
    let name: String
    let phone: String
    let address: String
    let icon: String
}

let EmergencyContacts: [EmergencyContact] = [
    EmergencyContact(id: "police", name: "Police", phone: "110", address: "Emergency only", icon: "shield.fill"),
    EmergencyContact(id: "ambulance", name: "Ambulance", phone: "120", address: "Emergency medical", icon: "cross.case.fill"),
    EmergencyContact(id: "fire", name: "Fire Department", phone: "119", address: "Fire & rescue", icon: "flame.fill"),
    EmergencyContact(id: "wuhan-central", name: "Wuhan Central Hospital", phone: "027-82211555", address: "39 Shengli St, Jiang'an District", icon: "building.2.fill"),
    EmergencyContact(id: "tongji", name: "Tongji Hospital", phone: "027-83663666", address: "1095 Jiefang Ave, Qiaokou District", icon: "building.2.fill"),
    EmergencyContact(id: "zhongnan", name: "Zhongnan Hospital", phone: "027-67812999", address: "169 Donghu Rd, Wuchang District", icon: "building.2.fill"),
    EmergencyContact(id: "us-consulate", name: "US Embassy Beijing", phone: "010-8531-3000", address: "Wuhan consulate suspended — call Beijing for consular help", icon: "building.columns.fill"),
    EmergencyContact(id: "uk-consulate", name: "UK Consulate Wuhan", phone: "027-82701234", address: "66 Yanjiang Ave, Jiang'an District", icon: "building.columns.fill"),
    EmergencyContact(id: "france-consulate", name: "France Consulate Wuhan", phone: "027-65797900", address: "Xinhua Road, Jianghan District", icon: "building.columns.fill"),
    EmergencyContact(id: "pharmacy-chain", name: "Lianhua Pharmacy (24h)", phone: "027-82831234", address: "Multiple locations", icon: "pill.fill"),
]

struct EmergencyContactsView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Emergency Contacts")

            VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                ForEach(EmergencyContacts) { contact in
                    Button {
                        let clean = contact.phone.filter { $0.isNumber }
                        if let url = URL(string: "tel:\(clean)") {
                            openURL(url)
                        }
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
                                Text(contact.address)
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            Spacer()
                            Text(contact.phone)
                                .font(DesignSystem.Typeface.caption.weight(.semibold))
                                .foregroundStyle(DesignSystem.warmRed)
                            Image(systemName: "phone.fill")
                                .font(.caption2)
                                .foregroundStyle(DesignSystem.warmRed)
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, DesignSystem.Space.md)
                        .background(DesignSystem.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func contactIconColor(_ id: String) -> Color {
        switch id {
        case "police", "ambulance", "fire": return DesignSystem.warmRed
        case _ where id.hasSuffix("hospital"): return DesignSystem.warmAmber
        case _ where id.hasSuffix("consulate"): return .blue
        case _ where id.hasSuffix("pharmacy"): return .green
        default: return DesignSystem.accent
        }
    }
}