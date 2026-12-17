import SwiftUI

// Персонажи Douceur: мягкие фигурки (цветок, сердце, подушка, капля, облачко)
// в шейдерных переходах цвета, с простыми личиками. Рисуются кодом.

enum BlobShape: CaseIterable {
    case flower, heart, pillow, drop, cloud
}

enum BlobPalette: CaseIterable {
    /// персик → розовый (как «Угловой свет»)
    case peach
    /// розовый → малиновый
    case pink
    /// сиреневый → фиолетовый (как «Два пятна»)
    case violet
    /// голубой → лиловый
    case sky
    /// мятный → лаймовый
    case mint

    var colors: [Color] {
        switch self {
        case .peach: [Color(hex: 0xFFD3A6), Color(hex: 0xFFAE86), Color(hex: 0xFF8FA0)]
        case .pink: [Color(hex: 0xFFB3D6), Color(hex: 0xFF77B4), Color(hex: 0xE45AB0)]
        case .violet: [Color(hex: 0xE6A4FF), Color(hex: 0xC175F2), Color(hex: 0x9E5BEA)]
        case .sky: [Color(hex: 0xBFE0FF), Color(hex: 0x9CB8FF), Color(hex: 0xB792FF)]
        case .mint: [Color(hex: 0xD9FBB0), Color(hex: 0xA8EDB8), Color(hex: 0x7FD9B4)]
        }
    }

    var ink: Color {
        switch self {
        case .peach: Color(hex: 0x7A3A2A)
        case .pink: Color(hex: 0x6E1F4A)
        case .violet: Color(hex: 0x3F1C6B)
        case .sky: Color(hex: 0x2A3570)
        case .mint: Color(hex: 0x1F5A45)
        }
    }
}

enum BlobFace {
    /// закрытые глаза-дужки и улыбка
    case happy
    /// глаза-точки и улыбка
    case smile
    /// сонный: прикрытые глаза
    case sleepy
    /// удивлённый: точки и «о»
    case surprised
    /// подмигивает
    case wink
}

struct BlobCharacter: View {
    var shape: BlobShape = .flower
    var palette: BlobPalette = .pink
    var face: BlobFace = .happy
    var size: CGFloat = 64
    /// Лёгкое покачивание (уважает «Уменьшение движения»).
    var floats = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        ZStack {
            body(shape)
                .fill(LinearGradient(colors: palette.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            // мягкий объём: светлое пятно сверху слева и тень снизу справа
            body(shape)
                .fill(RadialGradient(colors: [.white.opacity(0.55), .clear], center: UnitPoint(x: 0.3, y: 0.22),
                                     startRadius: 0, endRadius: size * 0.55))
            body(shape)
                .fill(RadialGradient(colors: [.clear, palette.colors.last!.opacity(0.35)], center: UnitPoint(x: 0.35, y: 0.3),
                                     startRadius: size * 0.35, endRadius: size * 0.8))
            FaceView(face: face, ink: palette.ink, size: size)
                .offset(y: faceOffset)
        }
        .frame(width: size, height: size)
        .drawingGroup()
        .shadow(color: palette.colors.last!.opacity(0.25), radius: size * 0.12, y: size * 0.08)
        .offset(y: floats && !reduceMotion && up ? -size * 0.05 : 0)
        .onAppear {
            guard floats, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { up = true }
        }
        .accessibilityHidden(true)
    }

    private var faceOffset: CGFloat {
        switch shape {
        case .heart: -size * 0.06
        case .drop: size * 0.12
        case .cloud: size * 0.04
        default: 0
        }
    }

    private func body(_ s: BlobShape) -> AnyShape {
        switch s {
        case .flower: AnyShape(FlowerShape())
        case .heart: AnyShape(SoftHeartShape())
        case .pillow: AnyShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).inset(by: size * 0.08))
        case .drop: AnyShape(DropShape())
        case .cloud: AnyShape(CloudShape())
        }
    }
}

private struct FaceView: View {
    var face: BlobFace
    var ink: Color
    var size: CGFloat

    var body: some View {
        Canvas { ctx, sz in
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            let eyeDX = sz.width * 0.13, eyeY = c.y - sz.height * 0.04
            let lw = max(1.2, sz.width * 0.035)
            let style = StrokeStyle(lineWidth: lw, lineCap: .round)
            func dot(_ x: CGFloat) {
                let r = sz.width * 0.045
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: eyeY - r * 1.2, width: r * 2, height: r * 2.4)), with: .color(ink))
            }
            func arcEye(_ x: CGFloat, down: Bool) {
                var p = Path()
                let w = sz.width * 0.07
                p.move(to: CGPoint(x: x - w, y: eyeY))
                p.addQuadCurve(to: CGPoint(x: x + w, y: eyeY), control: CGPoint(x: x, y: eyeY + (down ? w : -w)))
                ctx.stroke(p, with: .color(ink), style: style)
            }
            func line(_ x: CGFloat) {
                var p = Path()
                p.move(to: CGPoint(x: x - sz.width * 0.06, y: eyeY)); p.addLine(to: CGPoint(x: x + sz.width * 0.06, y: eyeY))
                ctx.stroke(p, with: .color(ink), style: style)
            }
            switch face {
            case .happy: arcEye(c.x - eyeDX, down: false); arcEye(c.x + eyeDX, down: false)
            case .smile, .surprised: dot(c.x - eyeDX); dot(c.x + eyeDX)
            case .sleepy: line(c.x - eyeDX); line(c.x + eyeDX)
            case .wink: dot(c.x - eyeDX); arcEye(c.x + eyeDX, down: false)
            }
            // рот
            let mouthY = eyeY + sz.height * 0.12
            if face == .surprised {
                let r = sz.width * 0.04
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: mouthY - r, width: r * 2, height: r * 2.2)), with: .color(ink), style: style)
            } else {
                var m = Path()
                let w = sz.width * (face == .sleepy ? 0.06 : 0.09)
                m.move(to: CGPoint(x: c.x - w, y: mouthY))
                m.addQuadCurve(to: CGPoint(x: c.x + w, y: mouthY), control: CGPoint(x: c.x, y: mouthY + w * 0.9))
                ctx.stroke(m, with: .color(ink), style: style)
            }
            // румянец
            if face == .happy || face == .smile || face == .wink {
                let r = sz.width * 0.05
                for x in [c.x - eyeDX * 1.75, c.x + eyeDX * 1.75] {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: mouthY - r * 0.9, width: r * 2, height: r * 1.3)),
                             with: .color(.white.opacity(0.35)))
                }
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Формы

struct FlowerShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let R = min(rect.width, rect.height) / 2
        let petal = R * 0.42, dist = R * 0.5
        for i in 0..<5 {
            let a = Double(i) * 2 * .pi / 5 - .pi / 2
            let pc = CGPoint(x: c.x + CGFloat(cos(a)) * dist, y: c.y + CGFloat(sin(a)) * dist)
            p.addEllipse(in: CGRect(x: pc.x - petal, y: pc.y - petal, width: petal * 2, height: petal * 2))
        }
        p.addEllipse(in: CGRect(x: c.x - dist, y: c.y - dist, width: dist * 2, height: dist * 2))
        return p
    }
}

struct SoftHeartShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.9))
        p.addCurve(to: CGPoint(x: w * 0.06, y: h * 0.4), control1: CGPoint(x: w * 0.3, y: h * 0.8), control2: CGPoint(x: w * 0.06, y: h * 0.62))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.22), control1: CGPoint(x: w * 0.06, y: h * 0.12), control2: CGPoint(x: w * 0.4, y: h * 0.08))
        p.addCurve(to: CGPoint(x: w * 0.94, y: h * 0.4), control1: CGPoint(x: w * 0.6, y: h * 0.08), control2: CGPoint(x: w * 0.94, y: h * 0.12))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.9), control1: CGPoint(x: w * 0.94, y: h * 0.62), control2: CGPoint(x: w * 0.7, y: h * 0.8))
        p.closeSubpath()
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

struct DropShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.06))
        p.addCurve(to: CGPoint(x: w * 0.88, y: h * 0.62), control1: CGPoint(x: w * 0.62, y: h * 0.24), control2: CGPoint(x: w * 0.88, y: h * 0.4))
        p.addCurve(to: CGPoint(x: w * 0.12, y: h * 0.62), control1: CGPoint(x: w * 0.88, y: h * 1.02), control2: CGPoint(x: w * 0.12, y: h * 1.02))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.06), control1: CGPoint(x: w * 0.12, y: h * 0.4), control2: CGPoint(x: w * 0.38, y: h * 0.24))
        p.closeSubpath()
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        let circles: [(CGFloat, CGFloat, CGFloat)] = [(0.3, 0.55, 0.24), (0.5, 0.42, 0.3), (0.72, 0.55, 0.24), (0.5, 0.62, 0.26)]
        for (x, y, r) in circles {
            p.addEllipse(in: CGRect(x: rect.minX + w * (x - r), y: rect.minY + h * (y - r), width: w * r * 2, height: h * r * 2))
        }
        return p
    }
}

// MARK: - Персонаж «Путешествий»: переливающийся ИИ-шар

/// Мягкий «моти»: купол сверху, чуть приплюснутый низ.
struct MochiShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h * 0.6))
        p.addCurve(to: CGPoint(x: w * 0.5, y: 0), control1: CGPoint(x: 0, y: h * 0.16), control2: CGPoint(x: w * 0.2, y: 0))
        p.addCurve(to: CGPoint(x: w, y: h * 0.6), control1: CGPoint(x: w * 0.8, y: 0), control2: CGPoint(x: w, y: h * 0.16))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h), control1: CGPoint(x: w, y: h * 0.9), control2: CGPoint(x: w * 0.8, y: h))
        p.addCurve(to: CGPoint(x: 0, y: h * 0.6), control1: CGPoint(x: w * 0.2, y: h), control2: CGPoint(x: 0, y: h * 0.9))
        p.closeSubpath()
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// Лавандовый шар в цветах иконки: внутри медленно переливаются розовый, персик и фиолетовый.
/// Без 3D-блика, личико спит. Дышит (scale), если не включено «Уменьшение движения».
struct TravelOrb: View {
    var size: CGFloat = 76
    var animated = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false
    @State private var swirl = false

    private var moving: Bool { animated && !reduceMotion }

    var body: some View {
        let h = size * 0.82
        ZStack {
            MochiShape().fill(LinearGradient(colors: [Color(hex: 0xD9CCFF), Color(hex: 0xBBA4FF)],
                                              startPoint: .top, endPoint: .bottom))
            // переливы внутри
            ZStack {
                blob(Color(hex: 0xFF9CCB), x: -0.22, y: 0.18, r: 0.42)
                blob(Color(hex: 0xFFC49E), x: 0.24, y: 0.26, r: 0.36)
                blob(Color(hex: 0x8C6BFF), x: 0.26, y: -0.2, r: 0.38)
                blob(Color(hex: 0xF3D9FF), x: -0.2, y: -0.24, r: 0.34)
            }
            .rotationEffect(.degrees(swirl ? 360 : 0))
            .blur(radius: size * 0.1)
            .frame(width: size, height: h)
            .clipShape(MochiShape())
            // мягкий внутренний свет, не блик
            MochiShape().fill(RadialGradient(colors: [.white.opacity(0.4), .white.opacity(0)],
                                             center: UnitPoint(x: 0.5, y: 0.62), startRadius: 0, endRadius: size * 0.4))
            face(h: h)
        }
        .frame(width: size, height: h)
        .compositingGroup()
        .shadow(color: Color(hex: 0x9B82FF).opacity(0.22), radius: size * 0.14, y: size * 0.1)
        .scaleEffect(moving && breathe ? 1.035 : 1, anchor: .bottom)
        .onAppear {
            guard moving else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { breathe = true }
            withAnimation(.linear(duration: 16).repeatForever(autoreverses: false)) { swirl = true }
        }
        .accessibilityHidden(true)
    }

    private func blob(_ color: Color, x: CGFloat, y: CGFloat, r: CGFloat) -> some View {
        Circle().fill(color.opacity(0.85))
            .frame(width: size * r * 2, height: size * r * 2)
            .offset(x: size * x, y: size * y)
    }

    private func face(h: CGFloat) -> some View {
        Canvas { ctx, sz in
            let ink = Color(hex: 0x2E2233)
            let eyeY = sz.height * 0.5, dx = sz.width * 0.17, w = sz.width * 0.065
            let style = StrokeStyle(lineWidth: max(1.4, sz.width * 0.024), lineCap: .round)
            for cx in [sz.width / 2 - dx, sz.width / 2 + dx] {
                var p = Path()
                p.move(to: CGPoint(x: cx - w, y: eyeY))
                p.addQuadCurve(to: CGPoint(x: cx + w, y: eyeY), control: CGPoint(x: cx, y: eyeY + w * 1.2))
                ctx.stroke(p, with: .color(ink), style: style)
            }
            var cheeks = ctx
            cheeks.addFilter(.blur(radius: 1.5))
            let cw = sz.width * 0.16, ch = sz.width * 0.095
            for cx in [sz.width / 2 - dx * 1.55, sz.width / 2 + dx * 1.55] {
                cheeks.fill(Path(ellipseIn: CGRect(x: cx - cw / 2, y: eyeY + sz.height * 0.1, width: cw, height: ch)),
                            with: .color(Color(hex: 0xFF7FA8).opacity(0.55)))
            }
        }
        .frame(width: size, height: h)
    }
}

// MARK: - Готовые компоновки

/// Группа из трёх персонажей, как на пине «Let's glow together».
struct BlobTrio: View {
    var size: CGFloat = 56
    var floats = true
    var body: some View {
        ZStack {
            BlobCharacter(shape: .flower, palette: .peach, face: .happy, size: size * 0.9, floats: floats)
                .offset(x: -size * 0.62, y: size * 0.12)
            BlobCharacter(shape: .flower, palette: .pink, face: .smile, size: size * 1.05, floats: floats)
                .offset(y: -size * 0.08)
            BlobCharacter(shape: .pillow, palette: .violet, face: .wink, size: size * 0.62, floats: floats)
                .offset(x: size * 0.66, y: size * 0.18)
        }
        .frame(width: size * 2.4, height: size * 1.2)
        .accessibilityHidden(true)
    }
}

/// Пустое состояние с персонажем и одной фразой.
struct BlobEmptyState: View {
    var shape: BlobShape = .cloud
    var palette: BlobPalette = .sky
    var face: BlobFace = .sleepy
    var text: String
    var body: some View {
        VStack(spacing: 14) {
            TravelOrb(size: 76)
            Text(text).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

struct MascotGallery: View {
    private let faces: [BlobFace] = [.happy, .smile, .sleepy, .surprised, .wink]
    private let palettes = BlobPalette.allCases
    private let shapes = BlobShape.allCases
    var body: some View {
        VStack(spacing: 22) {
            BlobTrio(size: 64, floats: false)
            ForEach(0..<5, id: \.self) { i in
                HStack(spacing: 12) {
                    ForEach(0..<5, id: \.self) { j in
                        BlobCharacter(shape: shapes[j], palette: palettes[i], face: faces[(i + j) % 5], size: 56)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }
}
