import SwiftUI
import PhotosUI
import VisionKit
import All2MDUI
import All2MDData

@main
struct All2MDApp: App {
    @State private var model = MDAppModel(
        engine: PlatformConversionEngine(),
        nerExtractor: PlatformNER.extract
    )

    var body: some Scene {
        WindowGroup {
            AppHostView(model: model)
                .onOpenURL { url in
                    model.convertFile(at: url)
                }
        }
    }
}

@MainActor
struct AppHostView: View {
    @Bindable var model: MDAppModel
    @State private var showScanOptions = false
    @State private var showScanner = false
    @State private var showPhotoPicker = false
    @State private var pickedItems: [PhotosPickerItem] = []

    var body: some View {
        MDAppRootView(model: model, onScanPaper: { showScanOptions = true })
            .confirmationDialog(
                L10n.t("Scan Paper (OCR)"),
                isPresented: $showScanOptions,
                titleVisibility: .visible
            ) {
                Button(L10n.t("Scan with Camera")) {
                    startCamera()
                }
                Button(L10n.t("Choose Photos")) {
                    showPhotoPicker = true
                }
                Button(L10n.t("Cancel"), role: .cancel) {}
            } message: {
                Text(L10n.t("3 pages free per file. Everything stays on this device."))
            }
            .fullScreenCover(isPresented: $showScanner) {
                DocumentScannerView(
                    onCapture: { images in
                        showScanner = false
                        if images.isEmpty {
                            model.errorMessage = L10n.t("No pages were captured.")
                        } else {
                            model.convertScannedImages(images, name: L10n.t("Scanned Pages"))
                        }
                    },
                    onCancel: {
                        showScanner = false
                    },
                    onError: { message in
                        showScanner = false
                        model.errorMessage = message
                    }
                )
                .ignoresSafeArea()
            }
            .photosPicker(
                isPresented: $showPhotoPicker,
                selection: $pickedItems,
                maxSelectionCount: 20,
                matching: .images,
                photoLibrary: .shared()
            )
            .onChange(of: pickedItems) { _, items in
                guard !items.isEmpty else { return }
                let selected = items
                pickedItems = []
                Task { @MainActor in
                    var images: [Data] = []
                    for item in selected {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            images.append(data)
                        }
                    }
                    if images.isEmpty {
                        model.errorMessage = L10n.t("Couldn’t load those photos.")
                    } else {
                        model.convertScannedImages(images, name: L10n.t("Scanned Pages"))
                    }
                }
            }
    }

    private func startCamera() {
        guard VNDocumentCameraViewController.isSupported else {
            model.errorMessage = L10n.t("Camera scanning isn’t available on this device.")
            return
        }
        showScanner = true
    }
}
