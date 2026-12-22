import SwiftUI

struct ChecklistItem: Identifiable, Codable {
    let id: UUID
    let text: String
    var isChecked: Bool

    init(id: UUID = UUID(), text: String, isChecked: Bool = false) {
        self.id = id
        self.text = text
        self.isChecked = isChecked
    }
}

struct ChecklistCategory: Identifiable, Codable {
    let id: UUID
    let name: String
    var items: [ChecklistItem]

    init(id: UUID = UUID(), name: String, items: [ChecklistItem]) {
        self.id = id
        self.name = name
        self.items = items
    }
}

let defaultCategories: [ChecklistCategory] = [
    ChecklistCategory(
        name: "Documents",
        items: [
            ChecklistItem(text: "Passport & visa"),
            ChecklistItem(text: "Hotel bookings"),
            ChecklistItem(text: "Train/plane tickets"),
            ChecklistItem(text: "Travel insurance"),
            ChecklistItem(text: "Bank cards / credit cards"),
            ChecklistItem(text: "Cash (CNY for emergencies)"),
            ChecklistItem(text: "International driving permit (if renting)"),
        ]
    ),
    ChecklistCategory(
        name: "Clothing",
        items: [
            ChecklistItem(text: "Comfortable walking shoes"),
            ChecklistItem(text: "Weather-appropriate outerwear"),
            ChecklistItem(text: "Light layers for indoors"),
            ChecklistItem(text: "Umbrella / rain jacket"),
            ChecklistItem(text: "Hat / sunglasses"),
            ChecklistItem(text: "Sunscreen"),
        ]
    ),
    ChecklistCategory(
        name: "Electronics",
        items: [
            ChecklistItem(text: "Phone + charger"),
            ChecklistItem(text: "Power bank"),
            ChecklistItem(text: "China adapter (Type A / C / I)"),
            ChecklistItem(text: "Portable charger"),
            ChecklistItem(text: "Camera + extra battery"),
            ChecklistItem(text: "VPN configured (if needed)"),
        ]
    ),
    ChecklistCategory(
        name: "Health & Toiletries",
        items: [
            ChecklistItem(text: "Prescription medications"),
            ChecklistItem(text: "Hand sanitizer"),
            ChecklistItem(text: "Pain relievers (ibuprofen/paracetamol)"),
            ChecklistItem(text: "Motion sickness pills"),
            ChecklistItem(text: "Stomach medicine"),
            ChecklistItem(text: "Personal toiletries"),
        ]
    ),
    ChecklistCategory(
        name: "Miscellaneous",
        items: [
            ChecklistItem(text: "Chinese phrasebook offline download"),
            ChecklistItem(text: "Translation app downloaded"),
            ChecklistItem(text: "Portable luggage lock"),
            ChecklistItem(text: "Reusable water bottle"),
            ChecklistItem(text: "Small backpack for day trips"),
        ]
    ),
]

@MainActor
final class PackingChecklistViewModel: ObservableObject {
    @Published var categories: [ChecklistCategory]
    private let userDefaultsKey = "packingChecklistItems"

    init() {
        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
           let decoded = try? JSONDecoder().decode([ChecklistCategory].self, from: data) {
            self.categories = decoded
        } else {
            self.categories = defaultCategories
        }
    }

    func toggleItem(_ item: ChecklistItem, in category: ChecklistCategory) {
        guard let categoryIndex = categories.firstIndex(where: { $0.id == category.id }),
              let itemIndex = categories[categoryIndex].items.firstIndex(where: { $0.id == item.id }) else {
            return
        }
        categories[categoryIndex].items[itemIndex].isChecked.toggle()
        save()
    }

    func toggleItemById(_ itemId: UUID, in categoryId: UUID) {
        guard let categoryIndex = categories.firstIndex(where: { $0.id == categoryId }),
              let itemIndex = categories[categoryIndex].items.firstIndex(where: { $0.id == itemId }) else {
            return
        }
        categories[categoryIndex].items[itemIndex].isChecked.toggle()
        // Every other mutator here persists; without this the row flips on screen and
        // reverts on the next launch, which is the one thing a packing list must not do.
        save()
    }

    func toggleCategory(_ category: ChecklistCategory) {
        // Toggle all items in category
        guard let categoryIndex = categories.firstIndex(where: { $0.id == category.id }) else {
            return
        }
        let allChecked = categories[categoryIndex].items.allSatisfy(\.isChecked)
        for i in categories[categoryIndex].items.indices {
            categories[categoryIndex].items[i].isChecked = !allChecked
        }
        save()
    }

    func resetAll() {
        categories = defaultCategories
        save()
    }

    func seasonPreset(_ season: String) {
        categories = defaultCategories
        switch season {
        case "Winter":
            // Add winter items
            if var winter = categories.first(where: { $0.name == "Clothing" }) {
                winter.items.append(ChecklistItem(text: "Warm coat / jacket"))
                winter.items.append(ChecklistItem(text: "Gloves"))
                winter.items.append(ChecklistItem(text: "Scarf"))
                winter.items.append(ChecklistItem(text: "Thermal layers"))
                updateCategory(winter)
            }
        case "Summer":
            if var summer = categories.first(where: { $0.name == "Clothing" }) {
                summer.items.append(ChecklistItem(text: "Light, breathable clothes"))
                summer.items.append(ChecklistItem(text: "Hat for sun protection"))
                updateCategory(summer)
            }
        default:
            break
        }
        save()
    }

    private func updateCategory(_ category: ChecklistCategory) {
        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index] = category
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(categories) {
            UserDefaults.standard.set(data, forKey: userDefaultsKey)
        }
    }

    var checkedCount: Int {
        categories.flatMap(\.items).filter(\.isChecked).count
    }

    var totalCount: Int {
        categories.flatMap(\.items).count
    }

    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(checkedCount) / Double(totalCount)
    }
}

struct PackingChecklistView: View {
    @StateObject private var vm = PackingChecklistViewModel()
    @State private var showResetConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            DesignSystem.sectionLabel("Packing Checklist")

            if vm.totalCount > 0 {
                VStack(spacing: 4) {
                    HStack {
                        Text("Progress: \(vm.checkedCount)/\(vm.totalCount)")
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textSecondary)
                        Spacer()
                    }
                    ProgressView(value: vm.progress)
                        .tint(DesignSystem.accent)
                }
                .padding(.bottom, DesignSystem.Space.sm)
            }

            seasonPresets

            ForEach(vm.categories) { category in
                categorySection(category: category)
            }

            Button(role: .destructive) {
                showResetConfirmation = true
            } label: {
                Text("Reset Checklist")
                    .font(DesignSystem.Typeface.subheadline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(PressScaleButtonStyle())
            .tint(DesignSystem.warmRed)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous)
                    .fill(DesignSystem.surfaceMuted)
            )
            .confirmationDialog("Reset to default?", isPresented: $showResetConfirmation) {
                Button("Reset", role: .destructive) {
                    vm.resetAll()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will clear all your checked items and restore the default checklist.")
            }
        }
    }

    private var seasonPresets: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            Text("Season Preset:")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textSecondary)

            HStack(spacing: DesignSystem.Space.sm) {
                seasonButton("Spring", color: DesignSystem.seasonColor("spring"))
                seasonButton("Summer", color: DesignSystem.seasonColor("summer"))
                seasonButton("Autumn", color: DesignSystem.seasonColor("autumn"))
                seasonButton("Winter", color: DesignSystem.seasonColor("winter"))
            }
        }
    }

    private func seasonButton(_ season: String, color: Color) -> some View {
        Button {
            vm.seasonPreset(season)
        } label: {
            Text(season)
                .font(DesignSystem.Typeface.caption.weight(.medium))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(color.opacity(0.15))
                .clipShape(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    @ViewBuilder
    private func categorySection(category: ChecklistCategory) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
            HStack {
                Text(category.name)
                    .font(DesignSystem.Typeface.headline)
                    .foregroundStyle(DesignSystem.textPrimary)
                Spacer()
                Button {
                    vm.toggleCategory(category)
                } label: {
                    Text("Toggle All")
                        .font(DesignSystem.Typeface.caption2)
                        .foregroundStyle(DesignSystem.accent)
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            VStack(alignment: .leading, spacing: 2) {
                ForEach(category.items) { item in
                    let itemBinding = Binding(
                        get: { category.items.first(where: { $0.id == item.id })?.isChecked ?? false },
                        set: { newValue in
                            vm.toggleItemById(item.id, in: category.id)
                        }
                    )
                    Toggle(isOn: itemBinding) {
                        Text(item.text)
                            .font(DesignSystem.Typeface.body)
                            .foregroundStyle(item.isChecked ? DesignSystem.textTertiary : DesignSystem.textPrimary)
                            .strikethrough(item.isChecked)
                    }
                    .toggleStyle(.switch)
                    .tint(DesignSystem.accent)
                    .padding(.vertical, 4)
                }
            }
        }
        .padding()
        .background(DesignSystem.surfaceMuted)
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
    }
}