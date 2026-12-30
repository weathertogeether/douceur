import SwiftUI
import UIKit

/// Фото средства в плитке и карточке. На ровном фоне (магазин, «Убрать фон») баночка видна целиком,
/// а фон продолжается до краёв, поэтому рамки нет. Обычный снимок заполняет место, как раньше.
struct WholeProductPhoto: View {
    let data: Data
    let image: UIImage

    var body: some View {
        if let color = PhotoEdges.plainColor(of: data, image: image) {
            Color(uiColor: color).overlay { Image(uiImage: image).resizable().scaledToFit() }
        } else {
            Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill() }
        }
    }
}

enum PhotoEdges {
    private final class Entry { let color: UIColor?; init(_ color: UIColor?) { self.color = color } }
    private static let cache = NSCache<NSData, Entry>()

    /// То же по данным фото: считаем один раз, дальше из памяти.
    static func plainColor(of data: Data, image: UIImage) -> UIColor? {
        if let hit = cache.object(forKey: data as NSData) { return hit.color }
        let color = plainColor(of: image)
        cache.setObject(Entry(color), forKey: data as NSData)
        return color
    }

    /// Цвет краёв, если почти все они одного цвета; баночка может касаться края. Иначе nil.
    static func plainColor(of image: UIImage) -> UIColor? {
        let n = 24
        guard let source = image.cgImage else { return nil }
        var pixels = [UInt8](repeating: 255, count: n * n * 4)
        let drawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(source, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        guard drawn else { return nil }
        var edge: [[Int]] = []
        for y in 0..<n {
            for x in 0..<n where x == 0 || y == 0 || x == n - 1 || y == n - 1 {
                let i = (y * n + x) * 4
                edge.append([Int(pixels[i]), Int(pixels[i + 1]), Int(pixels[i + 2])])
            }
        }
        let middle = (0..<3).map { channel in edge.map { $0[channel] }.sorted()[edge.count / 2] }
        let close = edge.filter { pixel in (0..<3).allSatisfy { abs(pixel[$0] - middle[$0]) <= 10 } }
        guard Double(close.count) >= Double(edge.count) * 0.72 else { return nil }
        return UIColor(red: CGFloat(middle[0]) / 255, green: CGFloat(middle[1]) / 255, blue: CGFloat(middle[2]) / 255, alpha: 1)
    }
}
