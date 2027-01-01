import SwiftUI
import UIKit

/// Кадрирование аватара: фото можно увеличить двумя пальцами и сдвинуть; сохраняется только то, что в круге.
struct AvatarCropView: View {
    let image: UIImage
    var onDone: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private let maxScale: CGFloat = 5

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width - 48, 340)
            let base = baseSize(for: side)
            ZStack {
                Color.black.ignoresSafeArea()
                Image(uiImage: image)
                    .resizable()
                    .frame(width: base.width * scale, height: base.height * scale)
                    .offset(offset)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                // Затемнение вокруг круга. QA V1: та же система координат, что у фото, обводки и crop() —
                // вырез ставим через .position по центру безопасной зоны, а не центрируем по всему экрану.
                Rectangle()
                    .fill(Color.black.opacity(0.55))
                    .frame(width: geo.size.width + 400, height: geo.size.height + 400)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .mask {
                        ZStack {
                            Rectangle()
                                .frame(width: geo.size.width + 400, height: geo.size.height + 400)
                                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                            Circle()
                                .frame(width: side, height: side)
                                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    }
                    .allowsHitTesting(false)
                Circle()
                    .stroke(Color.white.opacity(0.9), lineWidth: 1.5)
                    .frame(width: side, height: side)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .allowsHitTesting(false)
                VStack {
                    Text(L("Переместите и масштабируйте"))
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.top, 24)
                    Spacer()
                    HStack {
                        Button(L("Отмена")) { dismiss() }
                            .font(.app(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(minWidth: 44, minHeight: 44)
                        Spacer()
                        Button(L("Готово")) {
                            if let cropped = crop(side: side, base: base) { onDone(cropped) }
                            dismiss()
                        }
                        .font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(minWidth: 44, minHeight: 44)
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 16)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                SimultaneousGesture(
                    MagnificationGesture()
                        .onChanged { value in
                            scale = min(max(lastScale * value, 1), maxScale)
                            offset = clamped(offset, side: side, base: base)
                        }
                        .onEnded { _ in
                            lastScale = scale
                            offset = clamped(offset, side: side, base: base)
                            lastOffset = offset
                        },
                    DragGesture()
                        .onChanged { value in
                            let raw = CGSize(width: lastOffset.width + value.translation.width,
                                             height: lastOffset.height + value.translation.height)
                            offset = clamped(raw, side: side, base: base)
                        }
                        .onEnded { _ in lastOffset = offset }
                )
            )
            .onTapGesture(count: 2) {
                withAnimation(.snappy) {
                    scale = scale > 1.5 ? 1 : 2
                    lastScale = scale
                    offset = clamped(offset, side: side, base: base)
                    lastOffset = offset
                }
            }
        }
        .statusBarHidden()
    }

    /// Размер фото при масштабе 1: короткая сторона заполняет круг.
    private func baseSize(for side: CGFloat) -> CGSize {
        let w = max(image.size.width, 1), h = max(image.size.height, 1)
        let k = side / min(w, h)
        return CGSize(width: w * k, height: h * k)
    }

    /// Фото не уезжает так, чтобы в круге появилась пустота.
    private func clamped(_ value: CGSize, side: CGFloat, base: CGSize) -> CGSize {
        let maxX = max((base.width * scale - side) / 2, 0)
        let maxY = max((base.height * scale - side) / 2, 0)
        return CGSize(width: min(max(value.width, -maxX), maxX), height: min(max(value.height, -maxY), maxY))
    }

    /// Обрезает исходное фото по кругу на экране (квадрат описанный вокруг круга).
    private func crop(side: CGFloat, base: CGSize) -> UIImage? {
        let upright = image.normalizedUp()
        guard let cg = upright.cgImage else { return nil }
        let shown = CGSize(width: base.width * scale, height: base.height * scale)
        // Центр круга относительно левого верхнего угла показанного фото.
        let centerX = shown.width / 2 - offset.width
        let centerY = shown.height / 2 - offset.height
        let pxPerPt = CGFloat(cg.width) / shown.width
        let rect = CGRect(x: (centerX - side / 2) * pxPerPt, y: (centerY - side / 2) * pxPerPt,
                          width: side * pxPerPt, height: side * pxPerPt).integral
            .intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard let cut = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: cut, scale: 1, orientation: .up)
    }
}

private extension UIImage {
    /// Поворачивает пиксели по ориентации, чтобы обрезка шла по тому, что видно на экране.
    func normalizedUp() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in draw(in: CGRect(origin: .zero, size: size)) }
    }
}
