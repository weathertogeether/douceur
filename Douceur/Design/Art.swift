import SwiftUI
import UIKit

// MARK: - Зерно

/// Мелкое зерно «бумаги». Генерируется один раз и кладётся поверх фонов с малой прозрачностью.
enum GrainImage {
    static let shared: UIImage = {
        let side = 160
        var generator = SystemRandomNumberGenerator()
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for i in 0..<(side * side) {
            let v = UInt8.random(in: 90...255, using: &generator)
            pixels[i * 4] = v; pixels[i * 4 + 1] = v; pixels[i * 4 + 2] = v
            pixels[i * 4 + 3] = 255
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let cg = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                         provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        return UIImage(cgImage: cg)
    }()
}

struct GrainOverlay: View {
    var opacity: Double = 0.07
    var body: some View {
        Image(uiImage: GrainImage.shared)
            .resizable(resizingMode: .tile)
            .opacity(opacity)
            .blendMode(.multiply)
            .allowsHitTesting(false)
    }
}

// MARK: - Мягкие пятна

/// Акварельные пятна: размытые круги разных оттенков.
struct SoftBlobs: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.80)).frame(width: w * 0.7).offset(x: -w * 0.28, y: -h * 0.18)
                Circle().fill(Color(red: 0.80, green: 0.74, blue: 0.96)).frame(width: w * 0.8).offset(x: w * 0.30, y: h * 0.10)
                Circle().fill(Color(red: 1.0, green: 0.86, blue: 0.78)).frame(width: w * 0.5).offset(x: w * 0.05, y: h * 0.40)
            }
            .frame(width: w, height: h)
            .blur(radius: 34)
            .opacity(0.85)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Веточка

/// Ботаническая линия: изогнутый стебель с листьями.
struct SprigArt: View {
    var color: Color = Color.appViolet.opacity(0.35)
    var leaves: Int = 6

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var stem = Path()
            stem.move(to: CGPoint(x: w * 0.10, y: h * 0.96))
            stem.addQuadCurve(to: CGPoint(x: w * 0.82, y: h * 0.06), control: CGPoint(x: w * 0.12, y: h * 0.36))
            ctx.stroke(stem, with: .color(color), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

            for i in 1...leaves {
                let t = Double(i) / Double(leaves + 1)
                let x = (1 - t) * (1 - t) * w * 0.10 + 2 * (1 - t) * t * w * 0.12 + t * t * w * 0.82
                let y = (1 - t) * (1 - t) * h * 0.96 + 2 * (1 - t) * t * h * 0.36 + t * t * h * 0.06
                let side: Double = i % 2 == 0 ? 1 : -1
                let len = min(w, h) * (0.20 - 0.015 * Double(i))
                var leaf = Path()
                leaf.move(to: .zero)
                leaf.addQuadCurve(to: CGPoint(x: len, y: 0), control: CGPoint(x: len * 0.5, y: -len * 0.38))
                leaf.addQuadCurve(to: .zero, control: CGPoint(x: len * 0.5, y: len * 0.38))
                var t2 = CGAffineTransform(translationX: x, y: y)
                t2 = t2.rotated(by: side * (.pi / 3.2) - .pi / 6)
                ctx.fill(leaf.applying(t2), with: .color(color))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Карточка с характером

/// Фон «акварель + зерно + веточка» для главных блоков.
struct ArtCardBackground: View {
    var radius: CGFloat = 28
    var sprig: Bool = true
    var sprigAlignment: Alignment = .topTrailing
    var sprigSize: CGFloat = 96

    var body: some View {
        ZStack(alignment: sprigAlignment) {
            LinearGradient(colors: [Color.appBlush, Color.appLavender], startPoint: .topLeading, endPoint: .bottomTrailing)
            SoftBlobs().opacity(0.55)
            GrainOverlay()
            if sprig {
                SprigArt()
                    .frame(width: sprigSize, height: sprigSize)
                    .padding(14)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

// MARK: - Силуэты средств

enum GlyphKind: String, CaseIterable {
    case jar, serum, tube, spray, lipstick, palette, brush, shampoo, perfume, mascara, comb, sheetmask

    init(category: ProductCategory?) {
        switch category {
        case .shampoo: self = .shampoo
        case .fragrance: self = .perfume
        case .mask: self = .sheetmask
        case .mascara: self = .mascara
        case .hairCare, .scalpCare, .leaveInCare: self = .comb
        case .toner: self = .spray
        case .serum, .hairOil, .faceOil, .bodyOil: self = .serum
        case .cleanser, .bodyCleanser, .spf, .bodySPF: self = .tube
        case .lipstick, .lipGloss: self = .lipstick
        case .eyeshadow, .browMakeup: self = .palette
        case .eyeliner, .faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes: self = .brush
        case .some(let c) where c.group == .makeup: self = .palette
        default: self = .jar
        }
    }
}

/// Силуэт упаковки. Если в проекте есть картинка `glyph-<kind>`, показывается она, иначе рисуется вектором.
struct ProductGlyph: View {
    let kind: GlyphKind
    var size: CGFloat = 44
    /// Любая строка (название средства): по ней подбирается лёгкий оттенок, чтобы одинаковые силуэты не сливались.
    var seed: String = ""

    private var hue: Angle {
        guard !seed.isEmpty else { return .zero }
        let sum = seed.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 997 }
        return .degrees(Double(sum % 7) * 9 - 27)
    }

    var body: some View {
        if UIImage(named: "glyph-\(kind.rawValue)") != nil {
            ArtImage(name: "glyph-\(kind.rawValue)").scaledToFit().frame(width: size, height: size)
                .hueRotation(hue)
        } else {
            Canvas { ctx, sz in draw(&ctx, sz) }
                .frame(width: size, height: size)
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ sz: CGSize) {
        let u = min(sz.width, sz.height)
        func r(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rad: Double) -> Path {
            Path(roundedRect: CGRect(x: x * u, y: y * u, width: w * u, height: h * u), cornerRadius: rad * u)
        }
        func e(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
            Path(ellipseIn: CGRect(x: x * u, y: y * u, width: w * u, height: h * u))
        }
        let body = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [.white, Color(red: 0.90, green: 0.86, blue: 0.98)]),
            startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: u, y: u))
        let cap = GraphicsContext.Shading.color(Color(red: 0.42, green: 0.35, blue: 0.62))
        let blush = GraphicsContext.Shading.color(Color(red: 0.95, green: 0.62, blue: 0.68))
        let line = GraphicsContext.Shading.color(Color(red: 0.42, green: 0.35, blue: 0.62).opacity(0.35))
        let shadow = GraphicsContext.Shading.color(Color.black.opacity(0.07))
        ctx.fill(e(0.2, 0.86, 0.6, 0.08), with: shadow)

        switch kind {
        case .jar:
            ctx.fill(r(0.18, 0.44, 0.64, 0.42, 0.13), with: body); ctx.stroke(r(0.18, 0.44, 0.64, 0.42, 0.13), with: line, lineWidth: 1)
            ctx.fill(r(0.15, 0.30, 0.70, 0.16, 0.06), with: cap)
            ctx.fill(e(0.40, 0.58, 0.20, 0.16), with: blush)
        case .serum:
            ctx.fill(r(0.28, 0.46, 0.44, 0.40, 0.11), with: body); ctx.stroke(r(0.28, 0.46, 0.44, 0.40, 0.11), with: line, lineWidth: 1)
            ctx.fill(r(0.40, 0.36, 0.20, 0.12, 0.03), with: cap)
            ctx.fill(e(0.38, 0.10, 0.24, 0.30), with: blush)
        case .tube:
            var t = Path()
            t.move(to: CGPoint(x: 0.28 * u, y: 0.12 * u)); t.addLine(to: CGPoint(x: 0.72 * u, y: 0.12 * u))
            t.addLine(to: CGPoint(x: 0.66 * u, y: 0.76 * u)); t.addLine(to: CGPoint(x: 0.34 * u, y: 0.76 * u)); t.closeSubpath()
            ctx.fill(t, with: body); ctx.stroke(t, with: line, lineWidth: 1)
            ctx.fill(r(0.28, 0.08, 0.44, 0.06, 0.02), with: cap)
            ctx.fill(r(0.34, 0.76, 0.32, 0.12, 0.04), with: cap)
            ctx.fill(e(0.44, 0.34, 0.12, 0.12), with: blush)
        case .spray:
            ctx.fill(r(0.30, 0.42, 0.40, 0.44, 0.11), with: body); ctx.stroke(r(0.30, 0.42, 0.40, 0.44, 0.11), with: line, lineWidth: 1)
            ctx.fill(r(0.42, 0.32, 0.16, 0.12, 0.02), with: cap)
            ctx.fill(r(0.34, 0.18, 0.32, 0.14, 0.05), with: cap)
            ctx.fill(r(0.62, 0.20, 0.14, 0.05, 0.02), with: cap)
            ctx.fill(e(0.43, 0.58, 0.14, 0.14), with: blush)
        case .lipstick:
            ctx.fill(r(0.34, 0.54, 0.32, 0.32, 0.04), with: cap)
            ctx.fill(r(0.36, 0.46, 0.28, 0.09, 0.02), with: body)
            var s = Path()
            s.move(to: CGPoint(x: 0.40 * u, y: 0.46 * u)); s.addLine(to: CGPoint(x: 0.40 * u, y: 0.28 * u))
            s.addLine(to: CGPoint(x: 0.50 * u, y: 0.16 * u)); s.addLine(to: CGPoint(x: 0.60 * u, y: 0.22 * u))
            s.addLine(to: CGPoint(x: 0.60 * u, y: 0.46 * u)); s.closeSubpath()
            ctx.fill(s, with: blush)
        case .palette:
            ctx.fill(r(0.12, 0.28, 0.76, 0.48, 0.09), with: body); ctx.stroke(r(0.12, 0.28, 0.76, 0.48, 0.09), with: line, lineWidth: 1)
            let tints: [Color] = [Color(red: 0.95, green: 0.62, blue: 0.68), Color(red: 0.80, green: 0.72, blue: 0.96), Color(red: 1.0, green: 0.80, blue: 0.68),
                                  Color(red: 0.86, green: 0.62, blue: 0.80), Color(red: 0.98, green: 0.88, blue: 0.80), Color(red: 0.62, green: 0.54, blue: 0.82)]
            for i in 0..<6 {
                let cx = 0.22 + Double(i % 3) * 0.22, cy = 0.36 + Double(i / 3) * 0.20
                ctx.fill(e(cx, cy, 0.17, 0.15), with: .color(tints[i]))
            }
        case .brush:
            var c = ctx
            c.translateBy(x: 0.5 * u, y: 0.5 * u); c.rotate(by: .degrees(35)); c.translateBy(x: -0.5 * u, y: -0.5 * u)
            c.fill(r(0.46, 0.38, 0.08, 0.50, 0.04), with: cap)
            c.fill(r(0.43, 0.28, 0.14, 0.14, 0.03), with: body); c.stroke(r(0.43, 0.28, 0.14, 0.14, 0.03), with: line, lineWidth: 1)
            c.fill(e(0.38, 0.06, 0.24, 0.28), with: blush)
        case .sheetmask:
            ctx.fill(r(0.22, 0.26, 0.56, 0.52, 0.06), with: body); ctx.stroke(r(0.22, 0.26, 0.56, 0.52, 0.06), with: line, lineWidth: 1)
            ctx.fill(e(0.40, 0.44, 0.20, 0.16), with: blush)
        case .perfume:
            ctx.fill(r(0.26, 0.38, 0.48, 0.48, 0.14), with: body); ctx.stroke(r(0.26, 0.38, 0.48, 0.48, 0.14), with: line, lineWidth: 1)
            ctx.fill(r(0.42, 0.30, 0.16, 0.08, 0.02), with: cap)
            ctx.fill(e(0.38, 0.10, 0.24, 0.22), with: blush)
        case .mascara:
            ctx.fill(r(0.40, 0.30, 0.20, 0.56, 0.08), with: body); ctx.stroke(r(0.40, 0.30, 0.20, 0.56, 0.08), with: line, lineWidth: 1)
            ctx.fill(r(0.43, 0.14, 0.14, 0.18, 0.04), with: cap)
        case .comb:
            ctx.fill(r(0.18, 0.40, 0.64, 0.12, 0.05), with: cap)
            for i in 0..<7 { ctx.fill(r(0.20 + Double(i) * 0.085, 0.50, 0.04, 0.22, 0.02), with: cap) }
        case .shampoo:
            ctx.fill(r(0.30, 0.30, 0.40, 0.56, 0.11), with: body); ctx.stroke(r(0.30, 0.30, 0.40, 0.56, 0.11), with: line, lineWidth: 1)
            ctx.fill(r(0.42, 0.22, 0.16, 0.09, 0.02), with: cap)
            ctx.fill(r(0.38, 0.14, 0.30, 0.08, 0.03), with: cap)
            ctx.fill(e(0.43, 0.52, 0.14, 0.18), with: blush)
        }
    }
}

/// Картинка из папки Resources/Art (лежит в бандле как файл, а не в каталоге ассетов).
struct ArtImage: View {
    let name: String
    var body: some View {
        if let ui = UIImage(named: name) {
            Image(uiImage: ui).resizable()
        } else {
            Color.clear
        }
    }
}

/// Пустое состояние с акварельной картинкой, заголовком и подсказкой.
struct EmptyArtView: View {
    let art: String
    let title: String
    let message: String
    var size: CGFloat = 150

    var body: some View {
        VStack(spacing: 10) {
            ArtImage(name: art)
                .scaledToFit()
                .frame(height: size)
                .accessibilityHidden(true)
            Text(title)
                .font(.app(size: 22, weight: .bold))
                .foregroundStyle(Color.appInk)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.app(size: 14))
                .foregroundStyle(Color.appSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }
}
