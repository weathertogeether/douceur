import SwiftUI

/// Картинка средства без фото: баночка по типу; у своей категории значок, который выбрал человек.
struct TypePicture: View {
    let product: Product?
    var symbolSize: CGFloat = 30
    var shadow = true

    var body: some View {
        if let product, product.customCategory != nil {
            Image(systemName: product.typeSymbol)
                .font(.system(size: symbolSize, weight: .light))
                .foregroundStyle(Color.bloomPlateIcon)
                .accessibilityHidden(true)
        } else {
            TypeArt(product.map { $0.hasCategory ? $0.category : .other } ?? .other, shadow: shadow)
        }
    }
}

/// Нарисованная баночка под тип средства: плитка без фото и значки категорий (решение 30.12).
/// Рисуется кодом в поле 100×150, без надписей и чужих брендов.
struct TypeArt: View {
    enum Shape { case pump, tube, jar, dropper, bottle, flip, spray, compact, palette, wand, pencil, lipstick, gloss, balm, brush, perfume, sheet, sunTube }
    enum Tone { case aqua, mint, lavender, gold, rose, sand, night }

    let shape: Shape
    let tone: Tone
    /// Тень под баночкой: на плитке нужна, в значке нет.
    var shadow = true
    @Environment(\.colorScheme) private var scheme

    init(_ category: ProductCategory, shadow: Bool = true) {
        (shape, tone) = Self.look(category)
        self.shadow = shadow
    }

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 100, size.height / 150)
            context.translateBy(x: (size.width - 100 * scale) / 2, y: (size.height - 150 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            var pen = Pen(context: context, tone: tone, night: scheme == .dark)
            if shadow { pen.ground(shape) }
            pen.draw(shape)
        }
        .aspectRatio(100 / 150, contentMode: .fit)
        .accessibilityHidden(true)
    }

    static func look(_ category: ProductCategory) -> (Shape, Tone) {
        switch category {
        case .cream: (.jar, .aqua)
        case .serum: (.dropper, .aqua)
        case .toner: (.bottle, .aqua)
        case .mask: (.sheet, .aqua)
        case .cleanser: (.pump, .aqua)
        case .eyeCream: (.tube, .aqua)
        case .faceOil: (.dropper, .gold)
        case .faceScrub: (.tube, .mint)
        case .spf: (.sunTube, .gold)
        case .faceActives: (.dropper, .lavender)
        case .shampoo: (.flip, .lavender)
        case .conditioner: (.tube, .lavender)
        case .hairMask: (.jar, .lavender)
        case .leaveInCare, .hairCare: (.spray, .lavender)
        case .hairOil: (.dropper, .gold)
        case .scalpCare: (.bottle, .lavender)
        case .bodyCare, .bodyCream: (.pump, .mint)
        case .bodyCleanser: (.flip, .mint)
        case .bodyScrub: (.jar, .mint)
        case .bodyOil: (.bottle, .gold)
        case .bodySPF: (.spray, .gold)
        case .lipScrub: (.jar, .rose)
        case .lipBalm: (.balm, .rose)
        case .lipCareOil, .lipOil: (.gloss, .gold)
        case .lashBrowSerum: (.wand, .aqua)
        case .lashBrowOil: (.wand, .gold)
        case .primer, .bodyMakeup: (.tube, .sand)
        case .foundation, .decorative: (.pump, .sand)
        case .concealer: (.gloss, .sand)
        case .colorCorrector: (.gloss, .mint)
        case .powder: (.compact, .sand)
        case .blush: (.compact, .rose)
        case .bronzer: (.compact, .gold)
        case .highlighter, .bodyHighlighter: (.compact, .lavender)
        case .settingSpray: (.spray, .aqua)
        case .eyeshadow, .browShadow: (.compact, .night)
        case .eyeshadowPalette: (.palette, .sand)
        case .eyeshadowBase: (.tube, .lavender)
        case .creamEyeshadow: (.jar, .gold)
        case .mascara, .browMascara: (.wand, .night)
        case .browGel: (.wand, .sand)
        case .eyeliner: (.pencil, .night)
        case .eyePencil: (.pencil, .lavender)
        case .browMakeup: (.pencil, .sand)
        case .lipLiner: (.pencil, .rose)
        case .lipstick: (.lipstick, .rose)
        case .lipGloss, .lipTint: (.gloss, .rose)
        case .faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes: (.brush, .sand)
        case .hairColor, .hairTint: (.tube, .night)
        case .hairGlitter, .bodyGlitter: (.spray, .gold)
        case .fragrance: (.perfume, .lavender)
        case .other: (.bottle, .mint)
        }
    }

    // MARK: Рисование

    private struct Pen {
        var context: GraphicsContext
        let tone: Tone
        /// Ночью чёрные детали светлее, иначе крышка теряется на тёмной плитке.
        let night: Bool

        /// Тень, основной цвет, блик.
        private var body: (Color, Color, Color) {
            switch tone {
            case .aqua: (Color(hex: 0x9FCFD3), Color(hex: 0xC9E9EA), Color(hex: 0xEFFBFB))
            case .mint: (Color(hex: 0x9DD3BE), Color(hex: 0xC8ECDD), Color(hex: 0xF0FBF6))
            case .lavender: (Color(hex: 0xB3A5E0), Color(hex: 0xD6CCF5), Color(hex: 0xF4F0FF))
            case .gold: (Color(hex: 0xDDBB6E), Color(hex: 0xF3DFA6), Color(hex: 0xFFF8E3))
            case .rose: (Color(hex: 0xD49A93), Color(hex: 0xEFC4BC), Color(hex: 0xFCEBE7))
            case .sand: (Color(hex: 0xD0AC90), Color(hex: 0xEBD0BA), Color(hex: 0xFBEFE4))
            case .night: dark
            }
        }
        private let metal = (Color(hex: 0xBFC0C8), Color(hex: 0xE6E6EB), Color(hex: 0xFFFFFF))
        private var dark: (Color, Color, Color) {
            night ? (Color(hex: 0x5C586E), Color(hex: 0x858199), Color(hex: 0xC3C0D2))
                : (Color(hex: 0x211F29), Color(hex: 0x3B3846), Color(hex: 0x77738A))
        }

        private func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous)
        }

        /// Цилиндр: свет слева, тень по краям.
        private func round(_ path: Path, _ c: (Color, Color, Color)) {
            let box = path.boundingRect
            context.fill(path, with: .linearGradient(
                Gradient(stops: [.init(color: c.0, location: 0), .init(color: c.1, location: 0.14), .init(color: c.2, location: 0.32),
                                 .init(color: c.1, location: 0.62), .init(color: c.0, location: 1)]),
                startPoint: CGPoint(x: box.minX, y: 0), endPoint: CGPoint(x: box.maxX, y: 0)))
        }

        private func shine(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ opacity: Double = 0.6) {
            context.fill(rect(x, y, w, h, w / 2), with: .color(.white.opacity(opacity)))
        }

        private func line(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ opacity: Double = 0.14) {
            context.fill(rect(x, y, w, 0.9, 0.4), with: .color(Color(hex: 0x16141C).opacity(opacity)))
        }

        func ground(_ shape: Shape) {
            let w: CGFloat = switch shape {
            case .jar, .compact, .palette, .sheet: 74
            case .pencil, .brush, .wand, .lipstick, .gloss, .balm: 34
            default: 54
            }
            var soft = context
            soft.addFilter(.blur(radius: 2.4))
            soft.fill(Path(ellipseIn: CGRect(x: 50 - w / 2, y: 140, width: w, height: 6)), with: .color(Color(hex: 0x16141C).opacity(0.16)))
        }

        mutating func draw(_ shape: Shape) {
            switch shape {
            case .jar:
                round(rect(14, 90, 72, 53, 14), body); shine(22, 97, 4, 36)
                round(rect(11, 66, 78, 27, 6), metal); line(11, 92, 78)
            case .dropper:
                round(rect(43, 8, 14, 24, 7), dark)
                round(rect(37, 29, 26, 17, 3), metal)
                round(rect(26, 45, 48, 98, 14), body); shine(33, 57, 4, 70)
                context.fill(rect(26, 82, 48, 61, 14), with: .color(.white.opacity(0.16)))
            case .bottle:
                round(rect(39, 10, 22, 27, 4), metal); line(39, 36, 22)
                round(rect(28, 37, 44, 106, 11), body); shine(34, 48, 4, 82)
            case .pump:
                round(rect(46, 14, 8, 20, 2), metal)
                round(rect(30, 9, 30, 9, 4), metal)
                round(rect(38, 31, 24, 13, 3), metal); line(38, 43, 24)
                round(rect(26, 44, 48, 99, 12), body); shine(33, 55, 4, 74)
            case .flip:
                round(rect(33, 18, 34, 24, 5), metal); line(33, 30, 34)
                round(rect(24, 41, 52, 102, 17), body); shine(31, 56, 4, 70)
            case .tube, .sunTube:
                var tube = Path()
                tube.move(to: CGPoint(x: 23, y: 10)); tube.addLine(to: CGPoint(x: 77, y: 10))
                tube.addLine(to: CGPoint(x: 69, y: 118)); tube.addLine(to: CGPoint(x: 31, y: 118)); tube.closeSubpath()
                round(tube, body)
                context.fill(rect(23, 8, 54, 9, 1.5), with: .color(body.0.opacity(0.55)))
                round(rect(32, 116, 36, 27, 5), shape == .tube ? metal : body); line(32, 117, 36)
                shine(35, 26, 4, 78)
                if shape == .sunTube {
                    context.fill(Path(ellipseIn: CGRect(x: 41, y: 48, width: 20, height: 20)), with: .color(.white.opacity(0.8)))
                }
            case .spray:
                round(rect(35, 9, 30, 32, 7), metal); line(35, 40, 30)
                round(rect(30, 41, 40, 102, 10), body); shine(36, 52, 4, 78)
            case .compact:
                round(rect(16, 40, 68, 50, 16), metal)
                context.fill(rect(22, 46, 56, 40, 12), with: .linearGradient(Gradient(colors: [.white, Color(hex: 0xD9E4EA)]),
                                                                           startPoint: CGPoint(x: 22, y: 46), endPoint: CGPoint(x: 78, y: 86)))
                round(rect(12, 90, 76, 53, 18), metal)
                context.fill(rect(20, 97, 60, 39, 13), with: .linearGradient(Gradient(colors: [body.2, body.1, body.0]),
                                                                           startPoint: CGPoint(x: 20, y: 97), endPoint: CGPoint(x: 80, y: 136)))
            case .palette:
                round(rect(8, 74, 84, 69, 10), dark)
                let pans: [UInt32] = [0xF1DDCB, 0xE3B7A3, 0xC98F7F, 0xB9A4FF, 0xBFE6E4, 0xF3DFA6]
                for (i, pan) in pans.enumerated() {
                    context.fill(rect(14 + CGFloat(i % 3) * 25, 81 + CGFloat(i / 3) * 29, 22, 26, 5), with: .color(Color(hex: pan)))
                }
            case .wand:
                round(rect(39, 8, 22, 62, 8), tone == .night ? dark : metal); line(39, 69, 22, 0.25)
                round(rect(38, 70, 24, 73, 7), body); shine(42, 78, 3, 54, 0.45)
            case .gloss:
                round(rect(39, 8, 22, 58, 5), dark)
                round(rect(43, 63, 14, 8, 1), metal)
                round(rect(36, 69, 28, 74, 7), body); shine(41, 77, 3.4, 54)
            case .pencil:
                round(rect(42, 10, 16, 14, 4), metal)
                round(rect(42, 22, 16, 92, 1), body)
                var wood = Path()
                wood.move(to: CGPoint(x: 42, y: 114)); wood.addLine(to: CGPoint(x: 58, y: 114))
                wood.addLine(to: CGPoint(x: 52.5, y: 134)); wood.addLine(to: CGPoint(x: 47.5, y: 134)); wood.closeSubpath()
                context.fill(wood, with: .color(Color(hex: 0xEFDCC6)))
                var tip = Path()
                tip.move(to: CGPoint(x: 47.5, y: 134)); tip.addLine(to: CGPoint(x: 52.5, y: 134)); tip.addLine(to: CGPoint(x: 50, y: 143)); tip.closeSubpath()
                context.fill(tip, with: .color(body.0))
                shine(45, 28, 2.6, 78, 0.45)
            case .lipstick:
                var stick = Path()
                stick.move(to: CGPoint(x: 39, y: 72)); stick.addLine(to: CGPoint(x: 39, y: 36))
                stick.addQuadCurve(to: CGPoint(x: 61, y: 22), control: CGPoint(x: 46, y: 18))
                stick.addLine(to: CGPoint(x: 61, y: 72)); stick.closeSubpath()
                round(stick, body)
                round(rect(36, 68, 28, 24, 2), metal)
                round(rect(32, 90, 36, 53, 5), dark); shine(37, 96, 3, 40, 0.25)
            case .balm:
                round(rect(35, 40, 30, 46, 6), metal); line(35, 85, 30, 0.25)
                round(rect(35, 86, 30, 57, 6), body); shine(40, 94, 3.4, 40)
            case .brush:
                var hair = Path()
                hair.move(to: CGPoint(x: 41, y: 58))
                hair.addCurve(to: CGPoint(x: 50, y: 8), control1: CGPoint(x: 26, y: 34), control2: CGPoint(x: 34, y: 10))
                hair.addCurve(to: CGPoint(x: 59, y: 58), control1: CGPoint(x: 66, y: 10), control2: CGPoint(x: 74, y: 34)); hair.closeSubpath()
                round(hair, body)
                round(rect(41, 56, 18, 24, 2), metal)
                round(rect(44, 79, 12, 64, 6), dark); shine(47, 86, 2, 46, 0.25)
            case .perfume:
                round(rect(38, 38, 24, 26, 4), dark)
                round(rect(43, 62, 14, 9, 1), metal)
                round(rect(18, 70, 64, 73, 13), body); shine(26, 80, 4, 50)
                context.fill(rect(18, 98, 64, 45, 13), with: .color(body.0.opacity(0.28)))
            case .sheet:
                round(rect(16, 26, 68, 117, 6), body)
                context.fill(rect(16, 26, 68, 9, 3), with: .color(body.0.opacity(0.45)))
                context.fill(Path(ellipseIn: CGRect(x: 32, y: 56, width: 36, height: 48)), with: .color(.white.opacity(0.75)))
                for x in [41.0, 53.0] { context.fill(Path(ellipseIn: CGRect(x: x, y: 72, width: 6.5, height: 4)), with: .color(body.0)) }
                context.fill(Path(ellipseIn: CGRect(x: 46, y: 89, width: 8, height: 3.4)), with: .color(body.0))
            }
        }
    }
}
