import SwiftUI

// MARK: - r20/r22: плитки в цветах основательницы + яркий белый контур, сочные значки
// Решение 20.12 (r22): вариант (а) — только ярче белый контур, без блика; значки «сочнее» везде.

enum R20 {
    /// Где новые плитки: «Уход», «Косметичка», «Все средства» (полка и знакомство).
    /// Тёплые и сиреневые плитки (сроки, статистика, Pro) — прежние.
    static func uses(_ s: BloomShader) -> Bool {
        switch s {
        case .tall, .cool, .sky: return true
        case .warm, .compact, .lilac: return false
        }
    }
}

extension BloomShader {
    /// Светлый текст — только на глубокой фиолетовой «Уход»: низ плитки насыщенный.
    var r20LightText: Bool { self == .tall }

    /// Сетка 3×3 цветов (сверху вниз, слева направо) — по 4 плиткам основательницы.
    var r20Mesh: [UInt32] {
        switch self {
        case .tall:      // розово-фиолетовая высокая
            [0xF6C6DE, 0xEFA3D9, 0xC58AF2,
             0xEE8CCF, 0xCF6ADF, 0xA25AF1,
             0xA669F0, 0x8B4BEE, 0x7C3EEA]
        case .compact:   // левая высокая, разложенная на широкую плашку: тот же розово-фиолетовый, светлее у текста
            [0xF8D0E4, 0xF3B4DC, 0xDDA6F2,
             0xF2A8D8, 0xE096E6, 0xB582F2,
             0xD3A8F2, 0xB07EF1, 0x9558EE]
        case .warm:      // розово-лавандовая широкая
            [0xD8C4EF, 0xF590C8, 0xC4AAF3,
             0xC2AFEF, 0xE8B2DD, 0xA28CF3,
             0xB3A2F1, 0xC6B6EF, 0x9C86F1]
        case .lilac:     // та же семья, розовое пятно справа
            [0xC9B6F2, 0xD7C2EF, 0xF4A2D2,
             0xB3A2F1, 0xD9C6F0, 0xB89BF3,
             0xA996F2, 0xBFAEF0, 0xA48EF2]
        case .cool:      // мятно-лаймовая
            [0x45C9A1, 0x34B497, 0x40BF9E,
             0x86E5BB, 0x72E1B7, 0x92E7C1,
             0xDCFBAA, 0xE3FCB2, 0xD4F8B6]
        case .sky:       // голубо-синяя: светлая слева (там текст), синяя волна справа
            [0xCFE0FF, 0xBCD2FF, 0x7088E6,
             0xC4D8FF, 0x93A9F2, 0x3248AD,
             0xB4CBFA, 0x7C8DDC, 0x58BEE2]
        }
    }
}

/// Фон плитки r20: mesh-градиент (iOS 18+), на iOS 17 — мягкие слои того же цвета.
struct R20TileBackground: View {
    var style: BloomShader
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let c = style.r20Mesh.map { Color(hex: $0) }
        Group {
            if #available(iOS 18.0, *) {
                MeshGradient(width: 3, height: 3, points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.58, 0.46], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1]
                ], colors: c)
            } else {
                ZStack {
                    LinearGradient(colors: [c[0], c[6]], startPoint: .top, endPoint: .bottom)
                    LinearGradient(colors: [c[2].opacity(0.0), c[2], c[8]], startPoint: .leading, endPoint: .trailing)
                        .opacity(0.7)
                    RadialGradient(colors: [c[4], c[4].opacity(0)], center: .center, startRadius: 0, endRadius: 160)
                }
            }
        }
        // Ночью — чуть глубже, без затемнения по краям.
        .brightness(scheme == .dark ? -0.07 : 0)
        .saturation(scheme == .dark ? 0.95 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Тонкое свечение изнутри к краю (белое или розоватое) + волосяной контур.
struct R20Rim<S: InsettableShape>: View {
    var shape: S
    /// Ширина свечения внутрь: у плиток шире, у значков тоньше.
    var glow: CGFloat = 14
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let rim = Color.white
        // r22: белый контур ярче — свечение плотнее и светлее, волосяная линия чётче.
        ZStack {
            shape.stroke(rim, lineWidth: glow)
                .blur(radius: glow * 0.5)
                .opacity(dark ? 0.6 : 0.92)
            shape.strokeBorder(rim.opacity(dark ? 0.7 : 1), lineWidth: glow >= 10 ? 1.5 : 1)
        }
        .clipShape(shape)
        .allowsHitTesting(false)
    }
}

// MARK: - Значки на кружках

/// Значок на кружке: подложка и символ из палитры 27.12 (`BloomTint`).
struct R20IconCircle: View {
    var systemName: String
    var tint: BloomTint
    var size: CGFloat
    var weight: Font.Weight = .medium
    /// В сетке выбора типа при создании днём символ тёмный, а не цветной.
    var lightJuicy = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(systemName: systemName).accessibilityHidden(true).font(.system(size: size * 0.44, weight: weight))
            .foregroundStyle(lightJuicy && scheme == .light ? ZoneTint.ink : tint.ink)
            .frame(width: size, height: size)
            .background(tint.soft, in: Circle())
    }
}

extension ZoneTint {
    /// Зона → оттенок значка: уход в акве, косметичка в лаванде, тело и волосы в мяте и золоте.
    static func tint(group: BeautyGroup, area: BeautyArea?) -> BloomTint {
        switch area {
        case .face: group == .care ? .aqua : .lavender
        case .eyes: .lavender
        case .lips: .lavender
        case .brows: .gold
        case .body, .extra: .mint
        case .hair: .gold
        case nil: .aqua
        }
    }
}
