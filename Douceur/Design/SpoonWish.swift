import SwiftUI

// MARK: - Реплика Спуна на главной (сборка 23)
// Решение: вариант (в) — облачко появляется через ~0,5 с и вырастает из Спуна; во всё время суток
// хвостик-подводка к Спуну, как в варианте (а). Кружочков «мыслей» нет: это речь, а не мысли.

/// Центр Спуна по горизонтали в координатах шапки — чтобы хвостик смотрел точно на него.
struct SpoonCenterKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension View {
    func reportsSpoonCenter(in space: String) -> some View {
        background(GeometryReader { g in
            Color.clear.preference(key: SpoonCenterKey.self, value: g.frame(in: .named(space)).midX)
        })
    }

    /// Облачко висит под Спуном: правый край — на 30 pt правее его центра, длинная фраза переносится.
    func hangsUnderSpoon(_ spoonX: CGFloat) -> some View {
        frame(maxWidth: spoonX > 0 ? spoonX + 30 : .infinity, alignment: .trailing)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Облачко с хвостиком вверх, к Спуну.
struct BubbleShape: Shape {
    /// Расстояние от правого края облачка до хвостика.
    var tailFromTrailing: CGFloat = 30
    var radius: CGFloat = 16
    var tail = CGSize(width: 20, height: 10)

    func path(in r: CGRect) -> Path {
        let body = CGRect(x: r.minX, y: r.minY + tail.height, width: r.width, height: r.height - tail.height)
        var p = Path(roundedRect: body, cornerRadius: radius, style: .continuous)
        let x = min(max(body.maxX - tailFromTrailing, body.minX + radius + tail.width / 2), body.maxX - radius - tail.width / 2)
        var t = Path()
        t.move(to: CGPoint(x: x - tail.width / 2, y: body.minY + 0.5))
        t.addQuadCurve(to: CGPoint(x: x, y: r.minY), control: CGPoint(x: x - 2, y: body.minY - 1))
        t.addQuadCurve(to: CGPoint(x: x + tail.width / 2, y: body.minY + 0.5), control: CGPoint(x: x + 2, y: body.minY - 1))
        t.closeSubpath()
        p.addPath(t)
        return p
    }
}

/// Заливка облачка: нежная лаванда днём, приглушённая ночная лаванда в тёмной теме.
struct SpoonBubbleFill: ShapeStyle {
    func resolve(in env: EnvironmentValues) -> some ShapeStyle {
        env.colorScheme == .dark
            ? LinearGradient(colors: [Color(hex: 0x2E2742), Color(hex: 0x2A2338)], startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [Color(hex: 0xF4EEFF), Color(hex: 0xFBEFF6)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Облачко появляется через полсекунды после открытия главной: вырастает из-под Спуна, текст проявляется
/// следом, облачко остаётся. При «Уменьшении движения» — сразу, без анимации.
struct SpoonWishBubble: View {
    let text: String
    /// Центр Спуна по горизонтали от левого края шапки.
    let tailX: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var textShown = false

    var body: some View {
        let bubbleOn = shown || reduceMotion
        let textOn = textShown || reduceMotion
        Text(text)
            .font(.app(size: 15))
            .foregroundStyle(Color.bloomInk)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
            .opacity(textOn ? 1 : 0)
            .padding(.horizontal, 14)
            .padding(.top, 20).padding(.bottom, 10)
            .background {
                BubbleShape(radius: 18).fill(SpoonBubbleFill())
                    .overlay(BubbleShape(radius: 18).stroke(Color.bloomHairline, lineWidth: 1))
            }
            .scaleEffect(bubbleOn ? 1 : 0.4, anchor: .topTrailing)
            .opacity(bubbleOn ? 1 : 0)
            .hangsUnderSpoon(tailX)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.72).delay(0.5)) { shown = true }
                withAnimation(.easeOut(duration: 0.35).delay(0.85)) { textShown = true }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Спун говорит: \(text)")
            .accessibilityIdentifier("spoon-wish")
    }
}
