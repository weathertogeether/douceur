import SwiftUI

// MARK: - Карточка (r15/r16): крупное фото, закреплённая шапка (ореол убран в 1.2 (18))

struct CardScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Заглушка без фото: та же высота, очень лёгкая пастель, крупный значок типа и подсказка.
struct HeroPlaceholder: View {
    var icon: String
    /// Тип средства: вместо значка рисуем баночку. nil у своей категории.
    var category: ProductCategory?
    /// Значок и подсказка тают при прокрутке, чтобы не заезжать под часы (R15-13).
    var contentOpacity: Double = 1
    var body: some View {
        ZStack {
            Color.bloomCard
            RadialGradient(colors: [Color(light: Color(hex: 0xDDF1F1).opacity(0.8), dark: Color(hex: 0xC27A98).opacity(0.20)), .clear], center: .topLeading,
                           startRadius: 0, endRadius: 320)
            RadialGradient(colors: [Color(light: Color(hex: 0xE6DEFF).opacity(0.75), dark: Color(hex: 0x8D7AD6).opacity(0.24)), .clear], center: .bottomTrailing,
                           startRadius: 0, endRadius: 340)
            VStack(spacing: 16) {
                if let category {
                    TypeArt(category).frame(height: 190)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 64, weight: .ultraLight))
                        .foregroundStyle(Color.bloomPlateIcon)
                        .accessibilityHidden(true)
                }
                HStack(spacing: 6) {
                    Image(systemName: "camera").font(.system(size: 13, weight: .semibold))
                    Text("Добавить фото").font(.app(size: 15, weight: .semibold))
                }
                .foregroundStyle(Color.bloomInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .bloomSurface(Capsule())
                .bloomCardShadow()
            }
            .opacity(contentOpacity)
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
