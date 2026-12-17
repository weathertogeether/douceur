import SwiftUI
import UIKit

/// Цвет карточки из самого средства: оттенок макияжа или основные цвета фото.
/// Настройка «Цвет карточки» в профиле: стандартный (аура) или по средству.
enum CardColorMode: String, CaseIterable, Identifiable {
    case standard
    case product

    static let storageKey = "card-color-mode"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: "Стандартный"
        case .product: "По средству"
        }
    }
}

/// Цвет как тройка 0...1 (так его ждёт PhotoHalo).
typealias RGB = (Double, Double, Double)

enum ProductPalette {
    static func rgb(hex: String) -> RGB? {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        return (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
    }

    static func hex(_ c: RGB) -> String {
        String(format: "#%02X%02X%02X", Int((c.0 * 255).rounded()), Int((c.1 * 255).rounded()), Int((c.2 * 255).rounded()))
    }

    /// Ореол из одного цвета: сам цвет, светлее, и два соседа по цветовому кругу (аналоговая схема ±25°),
    /// с поднятой насыщенностью и яркостью — чтобы свечение было живым, а не грязным.
    static func halo(from colors: [RGB]) -> [RGB] {
        guard !colors.isEmpty else { return [] }
        var hsb = colors.map(toHSB)
        if hsb.count == 1 {
            let (h, s, b) = hsb[0]
            hsb = [(h, s, b), ((h + 0.07).truncatingRemainder(dividingBy: 1), s, b),
                   (h, s * 0.6, min(b + 0.15, 1)), ((h + 0.93).truncatingRemainder(dividingBy: 1), s, b)]
        }
        while hsb.count < 4 { hsb.append(hsb[hsb.count % max(colors.count, 1)]) }
        return hsb.prefix(4).map { h, s, b in
            // Почти серые фото не дают ореола — оставляем лёгкий цвет, но не «грязь».
            fromHSB(h, min(max(s * 1.15, 0.35), 0.85), min(max(b, 0.78), 1))
        }
    }

    static func toHSB(_ c: RGB) -> (Double, Double, Double) {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return (Double(h), Double(s), Double(b))
    }

    static func fromHSB(_ h: Double, _ s: Double, _ b: Double) -> RGB {
        var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, a: CGFloat = 0
        UIColor(hue: h, saturation: s, brightness: b, alpha: 1).getRed(&r, green: &g, blue: &bl, alpha: &a)
        return (Double(r), Double(g), Double(bl))
    }

    // MARK: Цвета фото

    /// До трёх основных цветов фото: уменьшаем до 24×24, отбрасываем белый фон и почти серое,
    /// группируем k-средними (k = 3), сортируем по размеру группы.
    static func dominantHex(from data: Data) -> [String] {
        guard let image = UIImage(data: data)?.cgImage else { return [] }
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))

        var points: [RGB] = []
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let c: RGB = (Double(pixels[i]) / 255, Double(pixels[i + 1]) / 255, Double(pixels[i + 2]) / 255)
            let (_, s, b) = toHSB(c)
            if b > 0.94 && s < 0.10 { continue }      // белый фон
            if b < 0.10 { continue }                  // тени
            if s < 0.12 { continue }                  // почти серое
            points.append(c)
        }
        // Совсем бесцветное фото — ореол по умолчанию.
        guard points.count >= 12 else { return [] }

        var centers: [RGB] = [points[0], points[points.count / 2], points[points.count - 1]]
        var assignment = [Int](repeating: 0, count: points.count)
        for _ in 0..<8 {
            for (i, p) in points.enumerated() {
                assignment[i] = (0..<centers.count).min { dist(p, centers[$0]) < dist(p, centers[$1]) } ?? 0
            }
            for k in 0..<centers.count {
                let members = points.indices.filter { assignment[$0] == k }.map { points[$0] }
                guard !members.isEmpty else { continue }
                let n = Double(members.count)
                centers[k] = (members.map(\.0).reduce(0, +) / n, members.map(\.1).reduce(0, +) / n, members.map(\.2).reduce(0, +) / n)
            }
        }
        let sizes = (0..<centers.count).map { k in assignment.filter { $0 == k }.count }
        let ordered = (0..<centers.count).sorted { sizes[$0] > sizes[$1] }.filter { sizes[$0] > 0 }
        var result: [RGB] = []
        for k in ordered where !result.contains(where: { dist($0, centers[k]) < 0.02 }) {
            result.append(centers[k])
        }
        return result.map(hex)
    }

    private static func dist(_ a: RGB, _ b: RGB) -> Double {
        let dr = a.0 - b.0, dg = a.1 - b.1, db = a.2 - b.2
        return dr * dr + dg * dg + db * db
    }
}

extension Product {
    /// Исходные цвета средства: оттенок макияжа, иначе цвета фото. Пусто — стандартная аура.
    var sourceColors: [RGB] {
        if supportsShade, let shade = ProductPalette.rgb(hex: shadeHex) { return [shade] }
        return photoPaletteHex.compactMap(ProductPalette.rgb(hex:))
    }

    /// Палитра ореола по средству (nil — стандартная).
    var haloPalette: [RGB]? {
        let colors = sourceColors
        return colors.isEmpty ? nil : ProductPalette.halo(from: colors)
    }

    /// Основной цвет для лёгкой подкраски фона карточки.
    var accentColor: Color? {
        guard let first = haloPalette?.first else { return nil }
        return Color(red: first.0, green: first.1, blue: first.2)
    }

    /// Пересчитать цвета фото (после выбора или удаления фото).
    func refreshPhotoPalette() {
        photoPaletteHex = photoData.map(ProductPalette.dominantHex(from:)) ?? []
    }
}
