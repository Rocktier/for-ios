import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import PhotosUI
import LongownCore
import LongownData

public struct OwnedItemDraft: Sendable {
    public let name: String
    public let price: Double
    public let currencyCode: String
    public let purchasedAt: Date
    public let category: ItemCategory
    public let warrantyExpiresAt: Date?
    public let photoData: Data?
    public let note: String?

    public init(
        name: String,
        price: Double,
        currencyCode: String,
        purchasedAt: Date,
        category: ItemCategory,
        warrantyExpiresAt: Date? = nil,
        photoData: Data? = nil,
        note: String? = nil
    ) {
        self.name = name
        self.price = price
        self.currencyCode = currencyCode
        self.purchasedAt = purchasedAt
        self.category = category
        self.warrantyExpiresAt = warrantyExpiresAt
        self.photoData = photoData
        self.note = note
    }
}

/// 10-second entry. Photo → name → price → date → category, with live rate preview.
/// Card-based layout also keeps the file type-checkable on macOS (no Form/Section ambiguity).
public struct AddItemSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    @State private var name = ""
    @State private var priceText = ""
    @State private var currencyCode: String
    @State private var purchasedAt = Date()
    @State private var category: ItemCategory = .tech
    @State private var hasWarranty = false
    @State private var warrantyDate = Date()
    @State private var note = ""
    @State private var photoData: Data?
    @State private var pickerItem: PhotosPickerItem?
    @State private var nameEdited = false
    @State private var priceEdited = false

    private let canSave: Bool
    private let onSave: (OwnedItemDraft) -> Void
    private let onLimitReached: () -> Void
    /// 显式关闭回调。sheet / push 都由宿主清绑定。
    private let onClose: (() -> Void)?
    private let isEditing: Bool
    private let embedded: Bool

    public init(
        defaultCurrency: String = "USD",
        canSave: Bool,
        onSave: @escaping (OwnedItemDraft) -> Void,
        onLimitReached: @escaping () -> Void,
        onClose: (() -> Void)? = nil,
        embedded: Bool = false
    ) {
        _currencyCode = State(initialValue: defaultCurrency)
        self.canSave = canSave
        self.onSave = onSave
        self.onLimitReached = onLimitReached
        self.onClose = onClose
        self.isEditing = false
        self.embedded = embedded
    }

    /// Prefills every field from an existing item for the edit path.
    public init(
        editing item: OwnedItem,
        initialPhotoData: Data? = nil,
        canSave: Bool,
        onSave: @escaping (OwnedItemDraft) -> Void,
        onLimitReached: @escaping () -> Void,
        onClose: (() -> Void)? = nil,
        embedded: Bool = false
    ) {
        _name = State(initialValue: item.name)
        _priceText = State(initialValue: String(item.price))
        _currencyCode = State(initialValue: item.currencyCode)
        _purchasedAt = State(initialValue: item.purchasedAt)
        _category = State(initialValue: item.category)
        _hasWarranty = State(initialValue: item.warrantyExpiresAt != nil)
        _warrantyDate = State(initialValue: item.warrantyExpiresAt ?? Date())
        _note = State(initialValue: item.note ?? "")
        _photoData = State(initialValue: initialPhotoData)
        self.canSave = canSave
        self.onSave = onSave
        self.onLimitReached = onLimitReached
        self.onClose = onClose
        self.isEditing = true
        self.embedded = embedded
    }

    private var price: Double {
        Double(priceText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && price > 0
    }

    public var body: some View {
        Group {
            if embedded {
                formBody
            } else {
                NavigationStack { formBody }
            }
        }
        .accessibilityIdentifier("add.item.sheet")
    }

    private var formBody: some View {
        ScrollView {
            VStack(spacing: 14) {
                photoSection
                basicsSection
                previewSection
                categorySection
                warrantySection
                noteSection
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        #endif
        .navigationTitle(String(localized: isEditing ? "Edit Item" : "New Item"))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(String(localized: "Cancel")) {
                    if let onClose { onClose() } else { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(String(localized: "Save")) { save() }
                    .disabled(!canSubmit)
                    .accessibilityIdentifier("add.save")
            }
            #if os(iOS)
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(String(localized: "Done")) {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil, from: nil, for: nil
                    )
                }
            }
            #endif
        }
    }

    private var photoSection: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(String(localized: "Photo"))
                #if os(iOS)
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    photoPickerLabel
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("add.photo")
                .onChange(of: pickerItem) { _, item in
                    Task {
                        guard let item,
                              let raw = try? await item.loadTransferable(type: Data.self)
                        else { return }
                        photoData = PhotoCompressor.compress(raw)
                    }
                }
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var photoPickerLabel: some View {
        #if canImport(UIKit)
        if let photoData, let image = UIImage(data: photoData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(alignment: .bottom) {
                    Text(String(localized: "Change photo"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(red: 0.08, green: 0.08, blue: 0.08).opacity(0.55), in: Capsule())
                        .padding(.bottom, 10)
                }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "photo.badge.plus")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(theme.accentText)
                Text(String(localized: "Add a photo"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(String(localized: "Tap to choose from your library"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 140)
            .background(theme.background.opacity(0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    .foregroundStyle(theme.accent.opacity(0.45))
            )
        }
        #else
        ItemThumb(data: photoData, name: name.isEmpty ? "?" : name, accent: theme.accent, textColor: theme.accentText)
        #endif
    }

    private var nameInvalid: Bool {
        nameEdited && name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var priceInvalid: Bool {
        priceEdited && price <= 0
    }

    private var basicsSection: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(String(localized: "Basics"))
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Name"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(String(localized: "Name"), text: $name)
                        .accessibilityIdentifier("add.name")
                        #if os(iOS)
                        .textFieldStyle(.roundedBorder)
                        #endif
                    if nameInvalid {
                        Text(String(localized: "Enter a name"))
                            .font(.caption)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("add.name.error")
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Price"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(String(localized: "Price"), text: $priceText)
                        .accessibilityIdentifier("add.price")
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        #endif
                    if priceInvalid {
                        Text(String(localized: "Enter a valid price"))
                            .font(.caption)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("add.price.error")
                    }
                }
                Picker(String(localized: "Currency"), selection: $currencyCode) {
                    ForEach(CurrencyFormat.supportedCodes, id: \.self) { Text($0).tag($0) }
                }
                DatePicker(
                    String(localized: "Purchase Date"),
                    selection: $purchasedAt,
                    displayedComponents: .date
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: name) { _, _ in nameEdited = true }
            .onChange(of: priceText) { _, _ in priceEdited = true }
        }
    }

    private var categorySection: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(String(localized: "Category"))
                Picker(String(localized: "Category"), selection: $category) {
                    ForEach(ItemCategory.allCases, id: \.self) { type in
                        Text(type.rawValue.capitalized).tag(type)
                    }
                }
                .pickerStyle(.menu)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var warrantySection: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(String(localized: "Warranty"))
                Toggle(String(localized: "Has Warranty"), isOn: $hasWarranty)
                if hasWarranty {
                    DatePicker(
                        String(localized: "Warranty Expires"),
                        selection: $warrantyDate,
                        displayedComponents: .date
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var noteSection: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(String(localized: "Note"))
                TextEditor(text: $note)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 60)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Preview the real held-rate using the draft's price and purchase date.
    private var previewDailyCost: Double {
        let draft = OwnedItem(
            name: name,
            category: category,
            price: price,
            currencyCode: currencyCode,
            purchasedAt: purchasedAt
        )
        return OwnershipEngine.dailyCost(of: draft)
    }

    private var previewSection: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(String(localized: "Starting Rate"))
                CostRateText(rate: previewDailyCost, currencyCode: currencyCode)
                if !canSave {
                    Text(String(localized: "Free plan holds 3 active items. Archive one or unlock Pro."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("add.preview")
    }

    private func save() {
        guard canSubmit else { return }
        guard canSave else {
            onLimitReached()
            return
        }
        onSave(OwnedItemDraft(
            name: name.trimmingCharacters(in: .whitespaces),
            price: price,
            currencyCode: currencyCode,
            purchasedAt: purchasedAt,
            category: category,
            warrantyExpiresAt: hasWarranty ? warrantyDate : nil,
            photoData: photoData,
            note: note.isEmpty ? nil : note
        ))
        // 宿主在异步保存完成（或触发第 4 件付费墙）后再关闭，避免先 dismiss 丢掉弹窗。
    }
}
