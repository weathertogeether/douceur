import SwiftUI

// MARK: - r20/r22: плитки в цветах основательницы + яркий белый контур, сочные значки
// Решение 20.12 (r22): вариант (а) — только ярче белый контур, без блика; значки «сочнее» везде.

enum R20 {
    /// Где новые плитки: «Уход», «Косметичка», «Все средства» (полка и знакомство).
    /// Тёплые и сиреневые плитки (сроки, статистика, Pro) — прежние.
    static func uses(_ s: BloomShader) -> Bool {
        switch s {
        case .tall, .cool, .sky: return true
        case .warm, .compact, .lilac, .water: return false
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
        case .warm, .water:      // розово-лавандовая широкая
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

// MARK: - Сочные значки

extension BloomTint {
    /// «Сочнее» (r20): пастель насыщеннее; ночью — глубже и темнее.
    var juicy: Color {
        switch self {
        case .lavender: Color(light: 0xDCD0FF, dark: 0x4A3B86)
        case .pink: Color(light: 0xFFCFE2, dark: 0x6E3157)
        case .peach: Color(light: 0xFFD6C8, dark: 0x6E3B33)
        case .mint: Color(light: 0xC8F0D8, dark: 0x22584A)
        case .violet: Color(light: 0xE0CCFF, dark: 0x543A8C)
        case .blue: Color(light: 0xCCDBFF, dark: 0x2F4687)
        case .lime: Color(light: 0xE4F6A6, dark: 0x4A5A1C)
        }
    }

    var juicyInk: Color {
        switch self {
        case .lavender: Color(light: 0x5A3FCF, dark: 0xD9CEFF)
        case .pink: Color(light: 0xC0306A, dark: 0xFFC6DD)
        case .peach: Color(light: 0xC0432C, dark: 0xFFCDBE)
        case .mint: Color(light: 0x23845A, dark: 0xBDF1D6)
        case .violet: Color(light: 0x7139D0, dark: 0xE0CCFF)
        case .blue: Color(light: 0x3159C4, dark: 0xC9D8FF)
        case .lime: Color(light: 0x4C6800, dark: 0xE4F6A6)
        }
    }
}

/// Значок на кружке «сочнее» (r20/r22): пастель насыщеннее, символ цветной.
struct R20IconCircle: View {
    var systemName: String
    var tint: BloomTint
    var size: CGFloat
    var weight: Font.Weight = .medium
    /// r22 (решение основательницы): в сетке выбора типа при создании (как r21) — днём картинка тёмная,
    /// розовый фон чуть светлее; везде остальное — цветная картинка.
    var lightJuicy = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(systemName: systemName).font(.system(size: size * 0.44, weight: weight))
            .foregroundStyle(lightJuicy && scheme == .light ? Color(hex: 0x2A2530) : tint.juicyInk)
            .frame(width: size, height: size)
            .background(lightJuicy && tint == .pink && scheme == .light ? Color(hex: 0xFFDCEA) : tint.juicy, in: Circle())
    }
}

extension ZoneTint {
    /// Зона → оттенок значка r20 (цвета зон те же семьи, что и раньше).
    static func tint(group: BeautyGroup, area: BeautyArea?) -> BloomTint {
        switch area {
        case .face: group == .care ? .pink : .peach
        case .eyes: .lavender
        case .lips: .pink
        case .brows: .peach
        case .body, .extra: .mint
        case .hair: .peach
        case nil: .lavender
        }
    }
}
