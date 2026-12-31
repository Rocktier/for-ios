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
    public let trackingMode: TrackingMode
    public let usageCount: Int
    public let serialNumber: String?
    public let receiptPhotoData: Data?
    public let status: ItemStatus
    public let coolingOffUntil: Date?
    public let maintenanceIntervalDays: Int?

    public init(
        name: String,
        price: Double,
        currencyCode: String,
        purchasedAt: Date,
        category: ItemCategory,
        warrantyExpiresAt: Date? = nil,
        photoData: Data? = nil,
        note: String? = nil,
        trackingMode: TrackingMode = .perDay,
        usageCount: Int = 0,
        serialNumber: String? = nil,
        receiptPhotoData: Data? = nil,
        status: ItemStatus = .active,
        coolingOffUntil: Date? = nil,
        maintenanceIntervalDays: Int? = nil
    ) {
        self.name = name
        self.price = price
        self.currencyCode = currencyCode
        self.purchasedAt = purchasedAt
        self.category = category
        self.warrantyExpiresAt = warrantyExpiresAt
        self.photoData = photoData
        self.note = note
        self.trackingMode = trackingMode
        self.usageCount = usageCount
        self.serialNumber = serialNumber
        self.receiptPhotoData = receiptPhotoData
        self.status = status
        self.coolingOffUntil = coolingOffUntil
        self.maintenanceIntervalDays = maintenanceIntervalDays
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
    @State private var trackingMode: TrackingMode = .perDay
    @State private var usageCount: Int = 1
    @State private var serialNumber = ""
    @State private var receiptPhotoData: Data?
    @State private var receiptPickerItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var nameEdited = false
    @State private var priceEdited = false
    @State private var hasMaintenance = false
    @State private var maintenanceDays = 90
    @State private var cleanCutout = false
    @State private var scanReceiptItem: PhotosPickerItem?
    @State private var isScanningReceipt = false
    @State private var isCuttingOut = false
    @State private var originalPhotoData: Data?
    @State private var cutoutTask: Task<Void, Never>?
    @State private var isAutoFilling = false
    @State private var autoFilledName: String?
    @State private var autoFilledPrice: String?
    @State private var showingProSheet = false

    private let canSave: Bool
    private let onSave: (OwnedItemDraft) -> Void
    private let onLimitReached: () -> Void
    /// 显式关闭回调。sheet / push 都由宿主清绑定。
    private let onClose: (() -> Void)?
    private let isEditing: Bool
    private let embedded: Bool
    private let isPro: Bool
    /// Host-supplied paywall view; AddItemSheet presents it as its own sheet so
    /// the in-progress draft survives the upsell.
    private let proPaywall: ((@escaping () -> Void) -> AnyView)?

    public init(
        defaultCurrency: String = "USD",
        canSave: Bool,
        isPro: Bool = false,
        proPaywall: ((@escaping () -> Void) -> AnyView)? = nil,
        onSave: @escaping (OwnedItemDraft) -> Void,
        onLimitReached: @escaping () -> Void,
        onClose: (() -> Void)? = nil,
        embedded: Bool = false
    ) {
        _currencyCode = State(initialValue: defaultCurrency)
        self.canSave = canSave
        self.isPro = isPro
        self.proPaywall = proPaywall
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
        initialReceiptPhotoData: Data? = nil,
        canSave: Bool,
        isPro: Bool = false,
        proPaywall: ((@escaping () -> Void) -> AnyView)? = nil,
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
        _originalPhotoData = State(initialValue: initialPhotoData)
        _trackingMode = State(initialValue: item.trackingMode)
        _usageCount = State(initialValue: max(1, item.usageCount))
        _serialNumber = State(initialValue: item.serialNumber ?? "")
        _receiptPhotoData = State(initialValue: initialReceiptPhotoData)
        _hasMaintenance = State(initialValue: item.maintenanceIntervalDays != nil)
        _maintenanceDays = State(initialValue: item.maintenanceIntervalDays ?? 90)
        self.canSave = canSave
        self.isPro = isPro
        self.proPaywall = proPaywall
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
        .sheet(isPresented: $showingProSheet, onDismiss: {
            if !isPro {
                // A preview-only cutout must not be saved after the upsell is dismissed.
                cleanCutout = false
                cutoutTask?.cancel()
                isCuttingOut = false
                if let originalPhotoData { photoData = originalPhotoData }
            }
        }) {
            if let proPaywall {
                proPaywall { showingProSheet = false }
            }
        }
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
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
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
                    .disabled(!canSubmit || isCuttingOut || isScanningReceipt)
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
                HStack {
                    SectionTitle(String(localized: "Photo"))
                    Spacer()
                    #if os(iOS)
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showingCamera = true
                        } label: {
                            Label(String(localized: "Camera"), systemImage: "camera")
                                .font(.caption.weight(.semibold))
                        }
                        .tint(theme.accentText)
                        .accessibilityIdentifier("add.camera")
                    }
                    #endif
                }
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
                        applyPhoto(raw)
                    }
                }
                .fullScreenCover(isPresented: $showingCamera) {
                    CameraCaptureView { captured in
                        if let captured {
                            applyPhoto(captured)
                        }
                        showingCamera = false
                    }
                    .ignoresSafeArea()
                }
                if photoData != nil {
                    Toggle(String(localized: "Clean Cutout"), isOn: $cleanCutout)
                        .accessibilityIdentifier("add.cutout")
                        .onChange(of: cleanCutout) { _, enabled in
                            cutoutTask?.cancel()
                            isCuttingOut = false
                            if enabled {
                                guard let source = originalPhotoData ?? photoData else {
                                    cleanCutout = false
                                    return
                                }
                                runCutout(on: source)
                                if !isPro {
                                    showingProSheet = true
                                }
                            } else if let originalPhotoData {
                                photoData = originalPhotoData
                            }
                        }
                    if !isPro {
                        Text(String(localized: "Clean Cutout is included in Longown Pro. Preview it now, then unlock once to keep it."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(isCuttingOut
                         ? String(localized: "Removing background on device…")
                         : String(localized: "Removes the background offline with Vision. Falls back to the original photo if it can’t isolate the item."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("add.cutout.note")
                }
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func applyPhoto(_ raw: Data) {
        cutoutTask?.cancel()
        cutoutTask = nil
        isCuttingOut = false
        cleanCutout = false
        Task {
            let compressed = await Task.detached { PhotoCompressor.compress(raw) }.value
            originalPhotoData = compressed
            photoData = compressed
        }
    }

    private func runCutout(on data: Data) {
        cutoutTask?.cancel()
        isCuttingOut = true
        cutoutTask = Task {
            let cutout = await Task.detached { ForegroundCutout.cutoutPNG(from: data) }.value
            guard !Task.isCancelled else { return }
            if let cutout {
                photoData = cutout
            } else {
                cleanCutout = false
                if let originalPhotoData { photoData = originalPhotoData }
            }
            isCuttingOut = false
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
                    Picker(String(localized: "Tracking Mode"), selection: $trackingMode) {
                        Text(String(localized: "By Day")).tag(TrackingMode.perDay)
                        Text(String(localized: "By Use")).tag(TrackingMode.perUse)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("add.trackingMode")
                    Text(
                        trackingMode == .perDay
                            ? String(localized: "Days since purchase")
                            : String(localized: "Tap +1 each wear or use")
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                if trackingMode == .perUse {
                    Stepper(value: $usageCount, in: 1...9999) {
                        HStack {
                            Text(String(localized: "Initial Uses"))
                                .font(.subheadline)
                            Spacer()
                            Text("\(usageCount)")
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(theme.accentText)
                        }
                    }
                    .accessibilityIdentifier("add.usageCount")
                }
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
            .onChange(of: name) { _, newValue in
                if isAutoFilling || newValue == autoFilledName { return }
                autoFilledName = nil
                nameEdited = true
            }
            .onChange(of: priceText) { _, newValue in
                if isAutoFilling || newValue == autoFilledPrice { return }
                autoFilledPrice = nil
                priceEdited = true
            }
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
                SectionTitle(String(localized: "Warranty & Records"))
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Serial Number"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(String(localized: "Optional — searchable in PDF export"), text: $serialNumber)
                        .accessibilityIdentifier("add.serialNumber")
                        #if os(iOS)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        #endif
                }
                Toggle(String(localized: "Has Warranty"), isOn: $hasWarranty)
                if hasWarranty {
                    DatePicker(
                        String(localized: "Warranty Expires"),
                        selection: $warrantyDate,
                        displayedComponents: .date
                    )
                }
                Toggle(String(localized: "Maintenance Reminder"), isOn: $hasMaintenance)
                    .accessibilityIdentifier("add.maintenance")
                if hasMaintenance {
                    Stepper(value: $maintenanceDays, in: 7...730, step: 7) {
                        HStack {
                            Text(String(localized: "Every"))
                                .font(.subheadline)
                            Spacer()
                            Text(String(
                                format: NSLocalizedString("%lld days", comment: ""),
                                maintenanceDays
                            ))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(theme.accentText)
                        }
                    }
                    .accessibilityIdentifier("add.maintenance.days")
                }
                #if os(iOS)
                PhotosPicker(selection: $scanReceiptItem, matching: .images) {
                    HStack {
                        Image(systemName: "text.viewfinder")
                            .foregroundStyle(theme.accentText)
                        Text(isScanningReceipt
                             ? String(localized: "Reading receipt on device…")
                             : String(localized: "Scan Receipt"))
                            .font(.subheadline)
                            .foregroundStyle(theme.foreground)
                        Spacer()
                        if isScanningReceipt {
                            ProgressView()
                        }
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("add.scanReceipt")
                .onChange(of: scanReceiptItem) { _, item in
                    guard let item else { return }
                    scanReceiptItem = nil
                    if !isPro {
                        if FreeUsage.remainingReceiptScans() <= 0 {
                            showingProSheet = true
                            return
                        }
                        FreeUsage.recordReceiptScan()
                    }
                    Task {
                        guard let raw = try? await item.loadTransferable(type: Data.self) else { return }
                        isScanningReceipt = true
                        defer { isScanningReceipt = false }
                        let compressed = await Task.detached { PhotoCompressor.compress(raw) }.value
                        receiptPhotoData = compressed
                        let lines = await Task.detached { ReceiptTextRecognizer.recognizeLines(from: raw) }.value
                        let parsed = ReceiptParser.parse(lines: lines)
                        isAutoFilling = true
                        defer { isAutoFilling = false }
                        if isEditing {
                            // Editing an existing item: attach the receipt and only fill
                            // fields that are still empty; never overwrite saved values.
                            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                               let merchant = parsed.merchantOrName, !merchant.isEmpty {
                                autoFilledName = merchant
                                name = merchant
                            }
                            if price <= 0, let total = parsed.total, total > 0 {
                                let formatted = total == total.rounded()
                                    ? String(format: "%.0f", total)
                                    : String(format: "%.2f", total)
                                autoFilledPrice = formatted
                                priceText = formatted
                            }
                        } else {
                            if !nameEdited, let merchant = parsed.merchantOrName, !merchant.isEmpty {
                                autoFilledName = merchant
                                name = merchant
                            }
                            if !priceEdited, let total = parsed.total, total > 0 {
                                let formatted = total == total.rounded()
                                    ? String(format: "%.0f", total)
                                    : String(format: "%.2f", total)
                                autoFilledPrice = formatted
                                priceText = formatted
                            }
                            if let date = parsed.date {
                                purchasedAt = date
                            }
                        }
                    }
                }
                PhotosPicker(selection: $receiptPickerItem, matching: .images) {
                    HStack {
                        Image(systemName: receiptPhotoData == nil ? "doc.badge.plus" : "doc.fill")
                            .foregroundStyle(theme.accentText)
                        Text(receiptPhotoData == nil
                             ? String(localized: "Attach Receipt Photo")
                             : String(localized: "Receipt Attached — Change"))
                            .font(.subheadline)
                            .foregroundStyle(theme.foreground)
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .onChange(of: receiptPickerItem) { _, item in
                    Task {
                        guard let item,
                              let raw = try? await item.loadTransferable(type: Data.self)
                        else { return }
                        receiptPhotoData = await Task.detached { PhotoCompressor.compress(raw) }.value
                    }
                }
                #endif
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

    /// Preview the real held-rate using the draft's price, date, and tracking mode.
    private var previewDailyCost: Double {
        let draft = OwnedItem(
            name: name,
            category: category,
            price: price,
            currencyCode: currencyCode,
            purchasedAt: purchasedAt,
            trackingMode: trackingMode,
            usageCount: trackingMode == .perUse ? usageCount : 0
        )
        return OwnershipEngine.effectiveCost(of: draft)
    }

    private var previewSection: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(String(localized: "Starting Rate"))
                CostRateText(
                    rate: previewDailyCost,
                    currencyCode: currencyCode,
                    unit: trackingMode == .perUse ? String(localized: "use") : String(localized: "day")
                )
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
        let cleanedSerial = serialNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(OwnedItemDraft(
            name: name.trimmingCharacters(in: .whitespaces),
            price: price,
            currencyCode: currencyCode,
            purchasedAt: purchasedAt,
            category: category,
            warrantyExpiresAt: hasWarranty ? warrantyDate : nil,
            photoData: photoData,
            note: note.isEmpty ? nil : note,
            trackingMode: trackingMode,
            usageCount: trackingMode == .perUse ? max(1, usageCount) : 0,
            serialNumber: cleanedSerial.isEmpty ? nil : cleanedSerial,
            receiptPhotoData: receiptPhotoData,
            maintenanceIntervalDays: hasMaintenance ? maintenanceDays : nil
        ))
        // 宿主在异步保存完成（或触发第 4 件付费墙）后再关闭，避免先 dismiss 丢掉弹窗。
    }
}

#if os(iOS)
private struct CameraCaptureView: UIViewControllerRepresentable {
    let onCapture: (Data?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCapture: onCapture) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onCapture: (Data?) -> Void
        init(onCapture: @escaping (Data?) -> Void) { self.onCapture = onCapture }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCapture(nil)
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let image = info[.originalImage] as? UIImage
            onCapture(image?.jpegData(compressionQuality: 0.9))
        }
    }
}
#endif
