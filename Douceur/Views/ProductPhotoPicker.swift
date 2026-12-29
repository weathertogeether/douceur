import SwiftUI
import Vision
import CoreImage
import UIKit

/// Подготовка фото средства: уменьшаем до 1600 px по длинной стороне и сжимаем в JPEG.
enum ProductPhoto {
    static func prepared(_ data: Data, maxSide: CGFloat = 1600, quality: CGFloat = 0.8) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        return prepared(image, maxSide: maxSide, quality: quality)
    }

    static func prepared(_ image: UIImage, maxSide: CGFloat = 1600, quality: CGFloat = 0.8) -> Data? {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    /// Средство без фона на белом квадрате с полями: баночки на полке выглядят одинаково.
    /// Всё считается на устройстве. nil, если предмет не нашёлся.
    static func withoutBackground(_ data: Data) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            guard let source = UIImage(data: data)?.cgImage else { return nil }
            let handler = VNImageRequestHandler(cgImage: source)
            let request = VNGenerateForegroundInstanceMaskRequest()
            guard (try? handler.perform([request])) != nil, let found = request.results?.first, !found.allInstances.isEmpty,
                  let buffer = try? found.generateMaskedImage(ofInstances: found.allInstances, from: handler,
                                                              croppedToInstancesExtent: true) else { return nil }
            let cut = CIImage(cvPixelBuffer: buffer)
            guard let image = CIContext().createCGImage(cut, from: cut.extent) else { return nil }
            return onWhite(UIImage(cgImage: image))
        }.value
    }

    /// Вырезанный предмет по центру белого квадрата, поля около 10% с каждой стороны.
    static func onWhite(_ item: UIImage) -> Data? {
        let side = (max(item.size.width, item.size.height) * 1.25).rounded()
        guard side > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            item.draw(at: CGPoint(x: (side - item.size.width) / 2, y: (side - item.size.height) / 2))
        }
        return prepared(image)
    }

    static var isCameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
}

/// Системная камера (на симуляторе камеры нет — пункт меню не показываем).
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
