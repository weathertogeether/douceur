import SwiftUI

// MARK: - Карточка (r15/r16): крупное фото, ровный ореол, закреплённая шапка

struct CardScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Ровное свечение по всему контуру фото: цвета идут по кругу (конический градиент) и медленно
/// перетекают, без отдельных пятен. При «Уменьшении движения» — статично.
/// r16 (основательница: «прикольно, но перетягивает внимание»): прозрачность и насыщенность
/// примерно вдвое ниже, радиус чуть меньше.
struct EvenHalo: View {
    var size: CGSize
    var radius: CGFloat
    var frozenPhase: Double? = nil
    var palette: [RGB]? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let standard: [RGB] = [
        (1.00, 0.55, 0.45),  // мягкий коралл
        (1.00, 0.56, 0.72),  // розовый
        (0.72, 0.58, 1.00),  // сирень
        (0.55, 0.66, 1.00),  // голубой
    ]

    private var colors: [Color] {
        let p = (palette?.isEmpty == false ? palette! : Self.standard)
        let list = p.map { Color(red: $0.0, green: $0.1, blue: $0.2) }
        return list + [list[0]]
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || frozenPhase != nil)) { ctx in
            // Полный оборот цветов — 24 с: переливание медленное, почти незаметное.
            let phase = frozenPhase ?? (reduceMotion ? 0.1 : ctx.date.timeIntervalSinceReferenceDate / 24)
            let angle = Angle.degrees(phase * 360)
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            ZStack {
                // Широкое мягкое поле за фото.
                shape
                    .fill(AngularGradient(colors: colors, center: .center, angle: angle))
                    .frame(width: size.width + 16, height: size.height + 16)
                    .blur(radius: 28)
                    .opacity(0.28)
                // Ровный ободок свечения по контуру.
                shape
                    .stroke(AngularGradient(colors: colors, center: .center, angle: angle), lineWidth: 20)
                    .frame(width: size.width + 4, height: size.height + 4)
                    .blur(radius: 18)
                    .opacity(0.38)
            }
            .saturation(0.55)
            .frame(width: size.width + 120, height: size.height + 120)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Заглушка без фото: та же высота, очень лёгкая пастель, крупный значок типа и подсказка.
struct HeroPlaceholder: View {
    var icon: String
    var body: some View {
        ZStack {
            Color.white
            RadialGradient(colors: [Color(hex: 0xFFE3EC).opacity(0.7), .clear], center: .topLeading,
                           startRadius: 0, endRadius: 320)
            RadialGradient(colors: [Color(hex: 0xE6DEFF).opacity(0.75), .clear], center: .bottomTrailing,
                           startRadius: 0, endRadius: 340)
            VStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 64, weight: .ultraLight))
                    .foregroundStyle(Color(hex: 0xA9A6B2))
                    .accessibilityHidden(true)
                HStack(spacing: 6) {
                    Image(systemName: "camera").font(.system(size: 13, weight: .semibold))
                    Text("Добавить фото").font(.app(size: 15, weight: .semibold))
                }
                .foregroundStyle(Color.bloomInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(Color.white, in: Capsule())
                .bloomCardShadow()
            }
        }
    }
}

/// Сколько прокручено (pt от исходного положения). iOS 18+: системная геометрия прокрутки;
/// iOS 17: через положение контента в именованном пространстве.
struct CardScrollTracker: ViewModifier {
    @Binding var scrollY: CGFloat
    @Binding var baseline: CGFloat?

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { g in
                g.contentOffset.y + g.contentInsets.top
            } action: { _, y in
                scrollY = y
            }
            .onPreferenceChange(CardScrollOffsetKey.self) { minY in
                if baseline == nil { baseline = minY }
            }
        } else {
            content.onPreferenceChange(CardScrollOffsetKey.self) { minY in
                if baseline == nil { baseline = minY }
                scrollY = (baseline ?? minY) - minY
            }
        }
    }
}
