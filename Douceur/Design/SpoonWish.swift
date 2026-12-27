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
    /// `reach` — на сколько облачко выходит вправо за центр Спуна.
    func hangsUnderSpoon(_ spoonX: CGFloat, reach: CGFloat = 30) -> some View {
        frame(maxWidth: spoonX > 0 ? spoonX + reach : .infinity, alignment: .trailing)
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
            : LinearGradient(colors: [Color(hex: 0xE9E0FF), Color(hex: 0xF0E6FC)], startPoint: .topLeading, endPoint: .bottomTrailing)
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
    /// Ширина шапки: облачко тянется вправо за Спуна, пока хватает места.
    @State private var available: CGFloat = 0

    /// Облачко больше стоит под Спуном, чем под приветствием: выходит вправо до 110 pt.
    private var reach: CGFloat {
        guard available > 0, tailX > 0 else { return 30 }
        return min(110, max(30, available - tailX))
    }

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
                BubbleShape(tailFromTrailing: reach, radius: 18).fill(SpoonBubbleFill())
                    .overlay(BubbleShape(tailFromTrailing: reach, radius: 18).stroke(Color.bloomHairline, lineWidth: 1))
            }
            .scaleEffect(bubbleOn ? 1 : 0.4, anchor: .topTrailing)
            .opacity(bubbleOn ? 1 : 0)
            .hangsUnderSpoon(tailX, reach: reach)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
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

// MARK: - Фразы волнения (r38)

extension SpoonEmotion {
    /// Реплика в облачке, если она зависит от эмоции, а не от времени суток. Сейчас только у «волнуется»:
    /// ночью одна из двух фраз (чередуются по дням), в остальное время одна. На «ты», без рода, без длинных тире.
    func wish(at mood: OrbMood, on date: Date = .now) -> String? {
        guard self == .worry else { return nil }
        guard mood == .night else { return "Загляни в сроки, там кое-что скоро закончится" }
        let night = ["Не спится. У одного средства срок совсем близко",
                     "Я посторожу полку, но загляни в сроки, ладно?"]
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return night[day % night.count]
    }
}

// MARK: - Всплески эмоций (r38)

/// Короткий «всплеск»: Спун на Главной несколько секунд показывает эмоцию и возвращается к обычной.
/// Событие может случиться не на Главной (карточка, лист добавления): тогда всплеск ждёт в `pending`,
/// а отсчёт начинается, когда Главная оказалась на экране и вызвала `start()`.
@MainActor
final class SpoonMoments: ObservableObject {
    static let shared = SpoonMoments()

    /// Сколько секунд длится всплеск.
    static let duration: Double = 6

    /// Ждёт показа на Главной.
    @Published private(set) var pending: SpoonEmotion?
    /// Показывается прямо сейчас.
    @Published private(set) var current: SpoonEmotion?
    private var endTask: Task<Void, Never>?

    /// Событие случилось. Новый всплеск заменяет прежний.
    func celebrate(_ emotion: SpoonEmotion) {
        pending = emotion
    }

    /// Событие отменили («Отменить» в плашке): всплеск этой эмоции снимается.
    func cancel(_ emotion: SpoonEmotion) {
        if pending == emotion { pending = nil }
        if current == emotion {
            endTask?.cancel()
            current = nil
        }
    }

    /// Главная на экране: показываем ожидающий всплеск и запускаем отсчёт.
    func start() {
        guard let emotion = pending else { return }
        pending = nil
        current = emotion
        endTask?.cancel()
        endTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.duration))
            guard !Task.isCancelled else { return }
            self?.current = nil
        }
    }
}
