import SwiftUI
import SwiftData

/// Заставка. Первый кадр — тот же шар, что на системном экране запуска и на иконке (по центру, 128 pt, белый фон).
/// Затем шар мягко растворяется в волну, фон уходит в цвет экрана (#F8FAFA), появляются название и линия загрузки.
/// Всё укладывается в обычное время заставки, ничего не удлиняем.
struct LoadingView: View {
    /// 0...1 — сколько уже готово; линия внизу заполняется по этому значению.
    var progress: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var textShown = false
    /// 0 — шар с иконки, 1 — волна.
    @State private var morph: Double = 0

    private let waveSize: CGFloat = 302
    private let orbSize: CGFloat = 128

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = geo.size.width
            // 1) шар по центру с названием под ним (группа «шар + название» по центру экрана);
            // 2) шар перетекает в волну, волна выше середины; под ней — только фраза.
            let orbY = h * 0.5 - 30
            let waveY = h * 0.40
            let ballY = orbY + (waveY - orbY) * morph
            ZStack {
                Color.bloomCard
                Color.bloomCanvas.opacity(morph)

                TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { context in
                    let t = reduceMotion ? 0 : max(0, context.date.timeIntervalSince(start))
                    wave(t: t)
                        .scaleEffect(0.42 + 0.58 * morph)
                        .opacity(morph)
                        .blur(radius: (1 - morph) * 10)
                }
                .position(x: w / 2, y: ballY)

                Image("LaunchOrb")
                    .resizable()
                    .frame(width: orbSize, height: orbSize)
                    .scaleEffect(1 + 0.5 * morph)
                    .opacity(1 - morph)
                    .blur(radius: morph * 14)
                    .position(x: w / 2, y: ballY)
                    .accessibilityHidden(true)

                // Название — только у шара; с началом перетекания уходит.
                // 20.12 (r22): название — розово-лавандовым градиентом.
                Text("Douceur")
                    .font(.display(size: 40))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0xEE86BA), Color(hex: 0xA98BFF)],
                                                    startPoint: .leading, endPoint: .trailing))
                    .opacity(max(0, 1 - morph * 2.2))
                    .position(x: w / 2, y: orbY + orbSize / 2 + 40)
                    .accessibilityLabel("Douceur")

                // На волне — только фраза: приглушённым серым, не чёрным (20.12); ночью — светлый серый.
                Text(L("Вся косметика – в одном месте"))
                    .font(.display(size: 22))
                    .padding(.horizontal, 32)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.bloomMuted)
                    .fixedSize()
                    .opacity(textShown ? 1 : 0)
                    .offset(y: textShown || reduceMotion ? 0 : 8)
                    .position(x: w / 2, y: waveY + waveSize / 2 + 26)

                loadingLine
                    .opacity(textShown ? 1 : 0)
                    .position(x: w / 2, y: h - 92)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            start = .now
            let args = ProcessInfo.processInfo.arguments
            // Только для проверки в симуляторе: `-splash-frame orb|mid|wave` замирает на кадре.
            if let i = args.firstIndex(of: "-splash-frame"), i + 1 < args.count {
                switch args[i + 1] {
                case "mid": morph = 0.5; textShown = false
                case "wave": morph = 1; textShown = true
                default: morph = 0; textShown = false
                }
                return
            }
            play()
        }
    }

    private func play() {
        // r21: сначала ~0,7 с шар с названием, потом перетекание в волну и фраза.
        withAnimation(.easeInOut(duration: reduceMotion ? 0.25 : 0.8).delay(reduceMotion ? 0.1 : 0.75)) { morph = 1 }
        withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.5).delay(reduceMotion ? 0.3 : 1.25)) { textShown = true }
    }

    private var loadingLine: some View {
        VStack(spacing: 12) {
            ProgressLine(progress: progress)
                .frame(width: 120, height: 3)
            Text(L("Загружаем вашу полку"))
                .font(.app(size: 13, weight: .medium))
                .foregroundStyle(Color.bloomMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Загружаем вашу полку"))
        .accessibilityValue(L("\(Int(progress * 100)) процентов"))
    }

    /// Волна дышит, чуть плывёт и поворачивается, цвета медленно переливаются,
    /// по ней раз в несколько секунд проходит мягкий блик. Всё стартует из покоя,
    /// чтобы не было скачка после экрана запуска.
    private func wave(t: Double) -> some View {
        // Плавный разгон первых ~0,8 с.
        let ramp = min(t / 0.8, 1)
        let amount = ramp * ramp * (3 - 2 * ramp)
        let breath = sin(t * 2 * .pi / 3.4)              // дыхание, 3,4 с
        let drift = sin(t * 2 * .pi / 5.1 + 0.6)          // медленный поворот, 5,1 с
        let hue = sin(t * 2 * .pi / 6.0)                  // перелив, 6 с
        let sweepCycle = 2.8
        let sweep = (t + 1.6).truncatingRemainder(dividingBy: sweepCycle) / sweepCycle   // 0...1

        let image = Image("Wave").resizable().scaledToFit()

        return image
            .overlay {
                // Блик: светлая диагональная полоса, видна только внутри волны.
                GeometryReader { geo in
                    let w = geo.size.width
                    LinearGradient(colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: w * 0.45, height: w * 1.6)
                        .rotationEffect(.degrees(22))
                        .position(x: -w * 0.4 + sweep * w * 1.8, y: w / 2)
                        .opacity(amount)
                }
                .mask(image)
                .blendMode(.plusLighter)
                .allowsHitTesting(false)
            }
            .hueRotation(.degrees(hue * 14 * amount))
            .scaleEffect(1 + breath * 0.025 * amount)
            .rotationEffect(.degrees(drift * 3.5 * amount))
            .offset(y: -breath * 5 * amount)
            .frame(width: waveSize, height: waveSize)
            .background {
                // Мягкое свечение под волной, дышит вместе с ней.
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xC9B6FF, opacity: 0.35), Color(hex: 0xFFB3CF, opacity: 0.12), .clear],
                                         center: .center, startRadius: 0, endRadius: waveSize * 0.55))
                    .frame(width: waveSize * 1.1, height: waveSize * 0.9)
                    .blur(radius: 24)
                    .opacity(0.6 + 0.4 * (breath * 0.5 + 0.5) * amount)
                    .scaleEffect(1 + breath * 0.04 * amount)
            }
            .accessibilityHidden(true)
    }
}

/// Тонкая линия загрузки: светлая дорожка и чёрное заполнение.
struct ProgressLine: View {
    var progress: Double
    /// Сборка 22: в светлой теме линия тёмно-серая (тон фразы на волне), а не чёрная; в тёмной — как было.
    static let fill = Color(light: Color(hex: 0x57545F), dark: Color.bloomInk)
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.bloomInk.opacity(0.08))
                Capsule().fill(Self.fill)
                    .frame(width: max(geo.size.height, geo.size.width * min(max(progress, 0), 1)))
            }
        }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var showsLoading = true
    @State private var progress = 0.0

    /// Заставка видна не меньше этого времени, чтобы не мигать. Раньше была фиксированная пауза 2,4 с
    /// после подготовки базы; теперь ждём только подготовку и это минимальное время.
    private let minimumDuration: Double = 2.0  // r21: шар с названием → волна с фразой
    /// Только для проверки в симуляторе: `-hold-splash` оставляет заставку на экране.
    private let holdsSplash = ProcessInfo.processInfo.arguments.contains("-hold-splash")

    var body: some View {
        ZStack {
            if showsLoading {
                LoadingView(progress: progress)
                    .transition(.opacity)
            } else {
                ContentView()
                    .transition(.opacity)
            }
        }
        .task {
            let start = Date.now
            withAnimation(.easeOut(duration: holdsSplash ? 8 : minimumDuration)) { progress = 0.8 }
            // Даём заставке отрисоваться до синхронной подготовки базы.
            try? await Task.sleep(for: .milliseconds(120))
            // Подготовка базы (справочник ~2000 брендов, миграции) — в фоне, заставка не замирает (BUG-24).
            let container = modelContext.container
            await Task.detached(priority: .userInitiated) {
                let background = ModelContext(container)
                AppBootstrap.prepare(context: background)
            }.value
            Lifecycle.sweep(context: modelContext)
            Task { await ExpiryReminders.shared.rescheduleAll(context: modelContext) }
            guard !holdsSplash else { return }
            let remaining = minimumDuration - Date.now.timeIntervalSince(start)
            if remaining > 0 { try? await Task.sleep(for: .seconds(remaining)) }
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.25)) { progress = 1 }
            try? await Task.sleep(for: .milliseconds(280))
            withAnimation(.easeInOut(duration: 0.35)) { showsLoading = false }
        }
    }
}

#Preview {
    LoadingView(progress: 0.5)
}
