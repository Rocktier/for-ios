import SwiftUI
import VisionKit
import All2MDUI

struct DocumentScannerView: UIViewControllerRepresentable {
    let onCapture: @MainActor ([Data]) -> Void
    let onCancel: @MainActor () -> Void
    let onError: @MainActor (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, onCancel: onCancel, onError: onError)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let onCapture: @MainActor ([Data]) -> Void
        private let onCancel: @MainActor () -> Void
        private let onError: @MainActor (String) -> Void

        init(
            onCapture: @escaping @MainActor ([Data]) -> Void,
            onCancel: @escaping @MainActor () -> Void,
            onError: @escaping @MainActor (String) -> Void
        ) {
            self.onCapture = onCapture
            self.onCancel = onCancel
            self.onError = onError
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            var images: [Data] = []
            for index in 0..<scan.pageCount {
                let image = scan.imageOfPage(at: index)
                if let data = image.jpegData(compressionQuality: 0.9) {
                    images.append(data)
                }
            }
            let handler = onCapture
            Task { @MainActor in
                handler(images)
            }
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            let handler = onCancel
            Task { @MainActor in
                handler()
            }
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            let handler = onError
            let message = L10n.t("Camera scanning failed. Check camera access in Settings.")
            Task { @MainActor in
                handler(message)
            }
        }
    }
}
