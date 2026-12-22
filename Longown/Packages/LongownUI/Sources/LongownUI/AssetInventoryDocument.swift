import SwiftUI
import LongownCore

/// A4 page rendered to CGImage by `ImageRenderer`, then assembled into a PDF.
/// Photos, prices, serial numbers and notes are included for insurance/tax filing.
public struct AssetInventoryDocument: View {
    @Environment(\.theme) private var theme

    private let items: [OwnedItem]
    private let photos: [UUID: Data]
    private let currencyCode: String

    public init(items: [OwnedItem], photos: [UUID: Data], currencyCode: String) {
        self.items = items
        self.photos = photos
        self.currencyCode = currencyCode
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Longown · Asset Inventory")
                .font(.title2.weight(.bold))
            Text(String(localized: "Private home inventory — generated on device"))
                .font(.caption)
                .foregroundStyle(.secondary)
            Divider()
            ForEach(items.prefix(12)) { item in
                HStack(alignment: .top, spacing: 12) {
                    ItemThumb(data: photos[item.id], name: item.name, accent: theme.accent, textColor: theme.accentText)
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name).font(.headline)
                        Text("\(String(localized: "Days held")): \(OwnershipEngine.daysHeld(of: item)) · \(CurrencyFormat.string(item.price, code: item.currencyCode))")
                            .font(.caption)
                        if let serial = item.serialNumber {
                            Text("\(String(localized: "Serial")): \(serial)").font(.caption2)
                        }
                        if let note = item.note {
                            Text(note).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                Divider().opacity(0.3)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(32)
        .background(Color.white)
        .foregroundColor(Color(red: 0.1, green: 0.1, blue: 0.1))
        .environment(\.theme, .green)
    }
}
