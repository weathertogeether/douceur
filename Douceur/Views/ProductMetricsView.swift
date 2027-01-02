import SwiftUI
import SwiftData

/// Оценка и показатели на карточке (дизайн r9): общая оценка звёздами + цветные ползунки 0–100 %.
/// На хорошем результате (≥90 % у положительных, ≤10 % у отрицательных вроде «Стянутости»)
/// у бегунка «вылетают» маленькие звёздочки.
struct ProductMetricsView: View {
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext

    private var definitions: [MetricDefinition] {
        MetricCatalog.definitions(for: product.hasCategory ? product.category : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            overall
                .bloomCard(radius: 24, padding: 18)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L("Показатели"))
                        .font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text(L("потяните ползунок"))
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                }
                .padding(.bottom, 6)

                if definitions.isEmpty {
                    Text(L("Выберите тип средства, и появятся показатели"))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                        .padding(.vertical, 12)
                }
                ForEach(Array(definitions.enumerated()), id: \.element.id) { index, definition in
                    if index > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                    MetricSliderRow(definition: definition,
                                    percent: product.metricPercent(for: definition.key)) { value in
                        product.setMetricPercent(definition.key, percent: value, context: modelContext)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
    }

    /// Общая оценка: крупное число и пять тёплых звёзд.
    private var overall: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L("Общая оценка"))
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
                // Точечная цифра, как на плитках; Playfair — только у заголовков экрана.
                if product.rating > 0 {
                    DotNumber(text: "\(product.rating),0", size: 28)
                        .padding(.top, 6)
                } else {
                    Text("–").font(.app(size: 22, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                RatingStars(value: product.rating, size: 26, spacing: 6, title: L("Общая оценка"), showsSpoon: true, spoonBelow: true) { value in
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.6)) { product.rating = value }
                }
                // 20.12: полный сброс — только этой кнопкой, с плашкой «Отменить».
                if product.rating > 0 {
                    Button {
                        let previous = product.rating
                        withAnimation(.snappy) { product.rating = 0 }
                        try? product.modelContext?.save()
                        UndoCenter.shared.offer(L("Оценка сброшена")) {
                            product.rating = previous
                            try? product.modelContext?.save()
                        }
                    } label: {
                        Text(L("Сбросить"))
                            .font(.app(size: 13, weight: .medium))
                            .foregroundStyle(Color.bloomMuted)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Сбросить общую оценку"))
                    .transition(.opacity)
                }
            }
        }
    }
}

// MARK: - Вид показателя: иконка и цвет

extension MetricDefinition {
    /// Отрицательный показатель: хорошо, когда близко к 0 % (стянутость, белые следы).
    var isNegative: Bool { lowerIsBetter }

    var symbol: String {
        switch key {
        case "hydration": "drop.fill"
        case "nourishment": "leaf.fill"
        case "comfort": "cloud.fill"
        case "cleansing": "bubbles.and.sparkles.fill"
        case "tightness": "arrow.down.right.and.arrow.up.left"
        case "density", "coverage": "circle.lefthalf.filled"
        case "longevity": "clock.fill"
        case "pigmentation": "paintpalette.fill"
        case "blending": "scribble.variable"
        case "volume": "arrow.up.and.down"
        case "length": "ruler.fill"
        case "softness": "wind"
        case "whiteCast": "circle.dotted"
        case "irritation": "flame.fill"
        case "oiliness": "sparkle"
        case "protection": "sun.max.fill"
        case "sillage": "sparkles"
        default: "circle.fill"
        }
    }

    var tint: BloomTint {
        switch key {
        case "hydration", "protection": .aqua
        case "nourishment", "longevity": .gold
        case "comfort", "pigmentation", "sillage": .lavender
        case "cleansing", "softness": .mint
        case "tightness", "whiteCast", "irritation", "oiliness": .lavender
        case "coverage", "density", "blending": .aqua
        default: .lavender
        }
    }

    /// Мягкий градиент дорожки из палитры 27.12 (светлый край → насыщенный).
    var gradient: [Color] {
        switch tint {
        case .aqua: [Color(hex: 0xDDF1F1), .bloomAquaLine]
        case .mint: [Color(hex: 0xDCF5EA), .bloomMint]
        case .lavender: [Color(hex: 0xECE6FD), .bloomLavender]
        case .gold: [Color(hex: 0xFBF5DF), Color(hex: 0xE3CF8A)]
        case .neutral: [Color.bloomLine, Color.bloomChevron]
        }
    }
}

// MARK: - Строка-ползунок

struct MetricSliderRow: View {
    let definition: MetricDefinition
    /// nil — ещё не оценено.
    let percent: Int?
    let onChange: (Int?) -> Void

    @State private var dragValue: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shown: Int? { dragValue.map { Int($0.rounded()) } ?? percent }

    private var isGreat: Bool {
        guard let shown else { return false }
        return definition.isNegative ? shown <= 10 : shown >= 90
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                R20IconCircle(systemName: definition.symbol, tint: definition.tint, size: 32, weight: .semibold)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(definition.title)
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    if definition.isNegative {
                        Text(L("чем меньше, тем лучше")).font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
                    }
                }
                Spacer(minLength: 8)
                // S2: сброс — отдельной маленькой кнопкой, а не долгим нажатием на ползунок.
                if percent != nil, dragValue == nil {
                    Button {
                        let saved = percent
                        onChange(nil)
                        Haptics.selection()
                        UndoCenter.shared.offer(L("«\(definition.title)»: оценка сброшена")) { onChange(saved) }
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.bloomMuted)
                            .frame(width: 32, height: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Сбросить оценку"))
                }
                HStack(spacing: 4) {
                    if isGreat {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(RatingStars.gold)
                            .transition(.scale(scale: 0.2).combined(with: .opacity))
                    }
                    Text(shown.map { AppLocale.percent($0) } ?? "–")
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(shown == nil ? Color.bloomMuted : Color.bloomInk)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.55), value: isGreat)
            }
            track
        }
        .padding(.vertical, 12)
        .task {
            // Только для видео: `-metric-demo` — ползунок сам доезжает до зоны звёздочек.
            guard ProcessInfo.processInfo.arguments.contains("-metric-demo"), let percent else { return }
            let from = definition.isNegative ? 45.0 : 55.0
            while !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.3)) { dragValue = from }
                try? await Task.sleep(for: .seconds(1.2))
                let steps = 24
                for i in 0...steps {
                    let t = Double(i) / Double(steps)
                    withAnimation(.linear(duration: 0.05)) { dragValue = from + (Double(percent) - from) * t }
                    try? await Task.sleep(for: .milliseconds(55))
                }
                try? await Task.sleep(for: .seconds(2.2))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(definition.title + (definition.isNegative ? L(", чем меньше, тем лучше") : ""))
        .accessibilityValue(shown.map { L("\($0) процентов") } ?? L("не оценено"))
        .accessibilityAction(named: L("Сбросить оценку")) { if percent != nil { onChange(nil) } }
        .accessibilityAdjustableAction { direction in
            let current = percent ?? (definition.isNegative ? 0 : 50)
            switch direction {
            case .increment: onChange(min(current + 10, 100))
            case .decrement: onChange(max(current - 10, 0))
            @unknown default: break
            }
        }
    }

    private var track: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let thumb: CGFloat = 26
            let fraction = CGFloat(shown ?? 0) / 100
            let x = thumb / 2 + (width - thumb) * fraction
            ZStack(alignment: .leading) {
                Capsule().fill(Color.bloomLine).frame(height: 10)
                if shown != nil {
                    Capsule()
                        .fill(LinearGradient(colors: definition.gradient, startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(x, 10), height: 10)
                }
                // Бегунок: белый круг с цветной точкой. Не оценено — пустой контур посередине.
                Circle()
                    .fill(Color.bloomKnob)
                    .frame(width: thumb, height: thumb)
                    .overlay(Circle().fill(shown == nil ? Color.dotEmpty : definition.gradient[1]).frame(width: 10, height: 10))
                    .shadow(color: Color.bloomShadow.opacity(0.16), radius: 4, y: 2)
                    .overlay(alignment: .top) {
                        StarBurst(isOn: isGreat).offset(y: -19)
                    }
                    // Не оценено — бегунок в начале пустой полосы, чтобы не читалось как 50 %.
                    .position(x: shown == nil ? thumb / 2 : x, y: 15)
                    .opacity(shown == nil ? 0.75 : 1)
            }
            .frame(height: 30)
            // 1.2 (19): жесты — через UIKit. Перетаскивание начинается только если палец пошёл вбок;
            // вертикальный свайп по ползунку отдаётся прокрутке страницы (раньше SwiftUI-жест её съедал).
            .overlay {
                HorizontalPanArea(
                    onTap: { x in
                        onChange(value(at: x, width: width, thumb: thumb))
                        UISelectionFeedbackGenerator().selectionChanged()
                    },
                    onChanged: { x in
                        let stepped = Double(value(at: x, width: width, thumb: thumb))
                        if dragValue != stepped { UISelectionFeedbackGenerator().selectionChanged() }
                        dragValue = stepped
                    },
                    onEnded: {
                        if let dragValue { onChange(Int(dragValue)) }
                        if isGreat { Haptics.soft() }
                        dragValue = nil
                    }
                )
            }
        }
        .frame(height: 30)
    }

    private func value(at x: CGFloat, width: CGFloat, thumb: CGFloat) -> Int {
        let raw = (x - thumb / 2) / max(width - thumb, 1) * 100
        return Int((min(max(raw, 0), 100) / 5).rounded()) * 5
    }
}

// MARK: - Звёздочки, которые «вылетают»

/// Три маленькие звезды над бегунком: при хорошем результате выпрыгивают пружиной и разлетаются веером.
/// Reduce Motion — просто появляются.
struct StarBurst: View {
    var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Только для снимков: `-stars-phase 0…1` замораживает момент вылета.
    static var debugPhase: Double? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-stars-phase"), i + 1 < args.count else { return nil }
        return Double(args[i + 1])
    }

    private let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, angle: Double, delay: Double)] = [
        (-14, 4, 9, -18, 0.00),
        (0, -6, 12, 0, 0.05),
        (14, 3, 8, 16, 0.10)
    ]

    var body: some View {
        let phase = Self.debugPhase
        ZStack {
            ForEach(Array(stars.enumerated()), id: \.offset) { _, s in
                let shown = isOn && (phase.map { $0 > s.delay * 4 } ?? true)
                let progress = phase.map { min(max(($0 - s.delay * 4) / 0.6, 0), 1) } ?? (isOn ? 1 : 0)
                Image(systemName: "star.fill")
                    .font(.system(size: s.size, weight: .bold))
                    .foregroundStyle(RatingStars.goldGradient)
                    .rotationEffect(.degrees(s.angle))
                    .scaleEffect(reduceMotion ? 1 : (shown ? 0.4 + 0.6 * progress : 0.2))
                    .offset(x: reduceMotion ? s.x : s.x * progress, y: reduceMotion ? s.y : s.y * progress + (1 - progress) * 14)
                    .opacity(shown ? 1 : 0)
                    .animation(reduceMotion ? .easeOut(duration: 0.2)
                               : .spring(response: 0.42, dampingFraction: 0.5).delay(s.delay), value: isOn)
            }
        }
        .frame(width: 44, height: 24)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Звёзды общей оценки

/// Пять звёзд в тёплом золотисто-персиковом цвете вместо чёрных точек. Нажатие ставит оценку,
/// повтор по выбранной — сбрасывает. Выбранная звезда коротко «подпрыгивает».
struct RatingStars: View {
    var value: Int
    var size: CGFloat = 22
    var spacing: CGFloat = 4
    var title = L("Оценка")
    /// После пятой звезды рядом на пару секунд выглядывает влюблённый Спун (30.12).
    var showsSpoon = false
    /// Спун под звёздами: сверху его закрыла бы закреплённая панель разделов (R21-7).
    var spoonBelow = false
    var onChange: ((Int) -> Void)? = nil

    static let gold = Color(hex: 0xFFB547)
    static let goldGradient = LinearGradient(colors: [Color(hex: 0xFFD36B), Color(hex: 0xFF9F6B)],
                                             startPoint: .top, endPoint: .bottom)

    @State private var bounced = 0
    @State private var peek = 0
    @State private var spoonShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(1...5, id: \.self) { score in
                let on = score <= value
                Image(systemName: "star.fill")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(on ? AnyShapeStyle(Self.goldGradient) : AnyShapeStyle(Color.dotEmpty))
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : (score == value ? bounced : 0))
                    .frame(width: size + 4, height: size + 6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        // 20.12: звезда ставит оценку, равную ей; повторное нажатие на выбранную ничего не сбрасывает
                        // (сброс — отдельной кнопкой «Сбросить»).
                        guard let onChange, score != value else { return }
                        onChange(score)
                        bounced += 1
                        if showsSpoon { if score == 5 { peek += 1 } else { spoonShown = false } }
                        UISelectionFeedbackGenerator().selectionChanged()
                    }
            }
        }
        .overlay(alignment: spoonBelow ? .bottomLeading : .topTrailing) {
            if spoonShown {
                MoodOrb(mood: .day, size: 42, emotion: .love, prop: SpoonProp.none)
                    .offset(y: spoonBelow ? 40 : -44)
                    .allowsHitTesting(false)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.3, anchor: spoonBelow ? .top : .bottom).combined(with: .opacity))
            }
        }
        .task(id: peek) {
            guard peek > 0 else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.65)) { spoonShown = true }
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) { spoonShown = false }
        }
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(value == 0 ? L("нет") : L("\(value) из 5"))
        .accessibilityAdjustableAction { direction in
            guard let onChange else { return }
            switch direction {
            case .increment: onChange(min(value + 1, 5))
            case .decrement: onChange(max(value - 1, 0))
            @unknown default: break
            }
        }
    }
}


/// Идёт ли сейчас перетаскивание ползунка: свайп разделов карточки в это время не начинается.
enum SliderGesture {
    @MainActor static var isActive = false
    /// Палец сейчас на ползунке — ставится в touchesBegan, раньше любого жеста (QA run 7:
    /// свайп разделов иногда решал раньше UIKit-жеста ползунка и перелистывал раздел).
    @MainActor static var isTouching = false
    @MainActor static var blocksSectionSwipe: Bool { isActive || isTouching }
}

/// Прозрачная зона для ползунка: касание и горизонтальное перетаскивание.
/// Вертикальный жест не начинается (`gestureRecognizerShouldBegin` = false) — его забирает прокрутка.
struct HorizontalPanArea: UIViewRepresentable {
    var onTap: (CGFloat) -> Void
    var onChanged: (CGFloat) -> Void
    var onEnded: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = PanAreaView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        pan.delegate = context.coordinator
        pan.cancelsTouchesInView = false
        view.addGestureRecognizer(pan)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap(_:)))
        tap.delegate = context.coordinator
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        view.tap = tap
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) { context.coordinator.parent = self }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: HorizontalPanArea
        init(_ parent: HorizontalPanArea) { self.parent = parent }

        /// Касание, которое останавливает прокрутку по инерции, — не оценка (QA run 7, неудобство 9).
        /// Перетаскивание вбок берётся и сразу после прокрутки (QA run 9, неудобство 8): ограничиваем только касание.
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard g is UITapGestureRecognizer,
                  let scroll = (g.view as? PanAreaView)?.enclosingScrollView else { return true }
            return !scroll.isDecelerating && !scroll.isDragging
        }

        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            let t = pan.translation(in: pan.view)
            let dx = max(abs(v.x), abs(t.x) * 10), dy = max(abs(v.y), abs(t.y) * 10)
            return dx > dy
        }

        @MainActor @objc func tap(_ g: UITapGestureRecognizer) {
            parent.onTap(g.location(in: g.view).x)
        }

        @MainActor @objc func pan(_ g: UIPanGestureRecognizer) {
            switch g.state {
            case .began:
                SliderGesture.isActive = true
                parent.onChanged(g.location(in: g.view).x)
            case .changed:
                parent.onChanged(g.location(in: g.view).x)
            case .ended, .cancelled, .failed:
                SliderGesture.isActive = false
                parent.onEnded()
            default: break
            }
        }
    }
}

/// Зона ползунка: касание ставит оценку, только если страница при этом не поехала —
/// тап ждёт, пока не откажется жест прокрутки (`require(toFail:)`).
final class PanAreaView: UIView {
    weak var tap: UITapGestureRecognizer?
    weak var enclosingScrollView: UIScrollView?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        SliderGesture.isTouching = true
        super.touchesBegan(touches, with: event)
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        SliderGesture.isTouching = false
        super.touchesEnded(touches, with: event)
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        SliderGesture.isTouching = false
        super.touchesCancelled(touches, with: event)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        var v = superview
        while let current = v, !(current is UIScrollView) { v = current.superview }
        guard let scroll = v as? UIScrollView, scroll !== enclosingScrollView else { return }
        enclosingScrollView = scroll
        if let tap { tap.require(toFail: scroll.panGestureRecognizer) }
    }
}


/// Свайп разделов карточки (QA run 9, B1): `UIPanGestureRecognizer` на вертикальной прокрутке,
/// работает одновременно с ней и начинается только при явно горизонтальном жесте.
/// Не начинается на ползунке, у левого края (жест «назад») и во вложенных горизонтальных лентах.
struct SectionSwipeArea: UIViewRepresentable {
    var onChanged: (CGFloat) -> Void
    var onEnded: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> InstallerView {
        let view = InstallerView()
        view.isUserInteractionEnabled = false
        view.coordinator = context.coordinator
        return view
    }

    func updateUIView(_ uiView: InstallerView, context: Context) { context.coordinator.parent = self }

    static func dismantleUIView(_ uiView: InstallerView, coordinator: Coordinator) { coordinator.detach() }

    final class InstallerView: UIView {
        weak var coordinator: Coordinator?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { coordinator?.detach(); return }
            var v = superview
            while let current = v, !(current is UIScrollView) { v = current.superview }
            if let scroll = v as? UIScrollView { coordinator?.attach(to: scroll) }
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: SectionSwipeArea
        private var pan: UIPanGestureRecognizer?
        private weak var scroll: UIScrollView?
        init(_ parent: SectionSwipeArea) { self.parent = parent }

        func attach(to scroll: UIScrollView) {
            guard self.scroll !== scroll else { return }
            detach()
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handle(_:)))
            pan.delegate = self
            pan.cancelsTouchesInView = false
            scroll.addGestureRecognizer(pan)
            self.pan = pan
            self.scroll = scroll
        }

        func detach() {
            if let pan { pan.view?.removeGestureRecognizer(pan) }
            pan = nil
        }

        /// Только явно горизонтальный жест: |dx| > 2·|dy|.
        static func isHorizontal(velocity v: CGPoint, translation t: CGPoint) -> Bool {
            let dx = max(abs(v.x), abs(t.x) * 10), dy = max(abs(v.y), abs(t.y) * 10)
            return dx > 2 * dy
        }

        @MainActor func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            if SliderGesture.blocksSectionSwipe { return false }
            guard let scroll else { return false }
            if touch.location(in: scroll.window).x < 28 { return false }
            // Вложенная горизонтальная лента (чипы и т. п.) листает себя, а не разделы.
            var v = touch.view
            while let current = v, current !== scroll {
                if let inner = current as? UIScrollView, inner.contentSize.width > inner.bounds.width + 1 { return false }
                if current is PanAreaView { return false }
                v = current.superview
            }
            return true
        }

        @MainActor func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer, !SliderGesture.blocksSectionSwipe else { return false }
            return Self.isHorizontal(velocity: pan.velocity(in: pan.view), translation: pan.translation(in: pan.view))
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        @MainActor @objc func handle(_ g: UIPanGestureRecognizer) {
            let dx = g.translation(in: g.view).x
            switch g.state {
            case .began, .changed:
                parent.onChanged(dx)
            case .ended:
                parent.onEnded(dx + g.velocity(in: g.view).x * 0.2)
            case .cancelled, .failed:
                parent.onEnded(0)
            default: break
            }
        }
    }
}
