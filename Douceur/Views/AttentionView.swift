import SwiftUI
import SwiftData

// Главная (по понравившемуся первому варианту 00-Home2) и «Сроки годности».

struct AttentionView: View {
    var openShelf: () -> Void = {}
    @Query private var products: [Product]
    @State private var showAddProduct = false
    @State private var showAddNote = false
    /// Только для снимков: `-open-calendar` сразу открывает календарь.
    @State private var showCalendar = ProcessInfo.processInfo.arguments.contains("-open-calendar")
    @State private var picker: QuickPick? = ProcessInfo.processInfo.arguments.contains("-open-used") ? .used : nil

    private var active: [Product] { products.filter { $0.state.isActive } }
    private var refill: [Product] { Product.refillSorted(products) }

    /// Ближайший ещё не вышедший срок.
    private var nearest: Product? {
        active
            .filter { ($0.daysUntilExpiry ?? -1) >= 0 }
            .min { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    /// Истёкшие и до 30 дней, ближайшие сверху.
    /// Все с вышедшим или истекающим (≤30 дн) сроком — по срочности: давно вышедшие первыми.
    private var needAttention: [Product] {
        AttentionSummary.sorted(active)
    }

    private var expiredCount: Int { active.filter { ($0.daysUntilExpiry ?? 0) < 0 }.count }

    /// Ревью r10: при просрочке большая плитка показывает само просроченное средство (последнее вышедшее).
    private var latestExpired: Product? {
        active.filter { ($0.daysUntilExpiry ?? 0) < 0 }
            .max { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    /// Вскрытые и тестируемые — то, чем пользуются.
    private var openedProducts: [Product] {
        active.filter { $0.state.impliesOpened }.sorted { a, b in
            if (a.state == .testing) != (b.state == .testing) { return a.state == .testing }
            return a.displayName < b.displayName
        }
    }

    /// «Использовала»: всё на полке — сначала вскрытые, потом новые (отметка откроет их).
    private var usableProducts: [Product] {
        openedProducts + active.filter { !$0.state.impliesOpened }.sorted { $0.displayName < $1.displayName }
    }

    @State private var mood = OrbMood.current()

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.top, 8)

                    // Пустая полка — по тому, что на полке, а не по всей базе с архивом (BUG-12).
                    if active.isEmpty {
                        WelcomeCard(addAction: { showAddProduct = true })
                            .padding(.top, 24)
                        if !refill.isEmpty {
                            RefillHomeBlock(products: refill).padding(.top, 28)
                        }
                    } else {
                        NavigationLink(destination: ExpiringProductsView()) {
                            NearestExpiryTile(product: latestExpired ?? nearest, expiredCount: expiredCount)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 24)

                        quickActions.padding(.top, 24)
                        // 1.2 (18): вход в статистику — белая плашка под тремя кнопками (решение основательницы).
                        StatsEntryRow().padding(.top, 12)

                        // 20.12: до двух — списком, больше — одна плашка «Истекает срок у N средств» → лист.
                        if needAttention.count > AttentionSummary.inlineLimit {
                            AttentionSummaryCard(products: needAttention)
                                .padding(.top, 28)
                        } else if !needAttention.isEmpty {
                            AttentionCard(products: needAttention)
                                .padding(.top, 28)
                        }

                        if !refill.isEmpty {
                            RefillHomeBlock(products: refill)
                                .padding(.top, 28)
                                .id("refill")
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
            .onAppear { homeVisible = true }
            .onDisappear { homeVisible = false }
            .task(id: moments.pending) { await startPendingMoment() }
            .onAppear {
                // Только для проверки: `-home-bottom` прокручивает к блоку «Пора обновить».
                if ProcessInfo.processInfo.arguments.contains("-home-bottom") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { proxy.scrollTo("refill", anchor: .center) }
                }
            }
            }
            .scrollIndicators(.hidden)
            .background { BloomBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showCalendar) { CalendarView() }
            .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                let now = OrbMood.current()
                if now != mood { withAnimation(.easeInOut) { mood = now } }
            }
            .sheet(isPresented: $showAddProduct) {
                NavigationStack { AddProductView() }
            }
            .sheet(isPresented: $showAddNote) {
                AddNoteView(initialDate: .now)
            }
            .sheet(item: $picker) { kind in
                ProductPickSheet(kind: kind,
                                 products: kind == .used ? usableProducts : active.sorted { $0.displayName < $1.displayName })
                    .presentationDetents([.medium, .large])
            }
        }
    }

    /// «Добрый вечер, Мария» — всегда одной строкой (см. ниже), Спун рядом,
    /// под приветствием — пожелание Спуна на сегодня. Если на полке есть просрочка — Спун грустит,
    /// а вместо пожелания тихая строка «Кое-что на полке уже просрочено», ведущая к срокам.
    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                // Решение основательницы: всегда без имени и всегда одного размера.
                // Пустая главная — без маленького Спуна: большой уже в карточке «Полка пока пуста».
                greetingWithOrb(greetingText, size: 34, orb: 44, showsOrb: !active.isEmpty)
                Spacer(minLength: 8)
            }
            if expiredCount > 0 {
                NavigationLink(destination: ExpiringProductsView()) {
                    HStack(spacing: 6) {
                        Circle().fill(Color.bloomExpText.opacity(0.75)).frame(width: 6, height: 6)
                        Text("Кое-что на полке уже просрочено")
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomInk)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.bloomMuted)
                    }
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Кое-что на полке уже просрочено. Открыть сроки")
            } else if !active.isEmpty {
                // Пожелание Спуна — только когда на полке что-то есть: иначе «любимая маска» звучит странно.
                // Сборка 23 (r23, вариант «в» + хвостик «а»): облачко-реплика вырастает из Спуна,
                // чтобы было видно, что это его слова. Ночью — такое же облачко, без кружочков «мыслей».
                // r38: когда Спун волнуется из-за срока, реплика об этом, а не обычное пожелание.
                SpoonWishBubble(text: steadyEmotion?.wish(at: mood) ?? mood.wish(), tailX: spoonX)
                    .padding(.top, 2)
            }
        }
        .coordinateSpace(name: "homeHeader")
        .onPreferenceChange(SpoonCenterKey.self) { spoonX = $0 }
    }

    /// «Добрый вечер» — без имени (решение основательницы).
    private var greetingText: String { mood.greeting }
    @State private var spoonX: CGFloat = 0

    private static func greetingFont(_ size: CGFloat) -> UIFont {
        let base = AppFont.uiFont(family: AppFont.titleFamily, size: size, weight: .medium)
        return UIFontMetrics.default.scaledFont(for: base, maximumPointSize: size * 1.3)
    }

    /// r38: эмоция Спуна поверх времени суток. Просрочка важнее (тогда nil и работает `isSad`);
    /// если просрочки нет, а ближайший срок (тот же, что в плитке «Ближайший срок») наступает
    /// в течение 7 дней — Спун волнуется. `-spoon <имя>` — принудительно, для снимков.
    /// Шаг 2: короткий всплеск (восторг, влюблён, удивлён) важнее просрочки и волнения, но не `-spoon`.
    private var spoonEmotion: SpoonEmotion? {
        if let forced = SpoonEmotion.forced { return forced }
        if let moment = moments.current { return moment }
        return steadyEmotion
    }

    /// То же без всплесков: от этого зависит реплика в облачке, чтобы текст не прыгал на 6 секунд.
    private var steadyEmotion: SpoonEmotion? {
        if let forced = SpoonEmotion.forced { return forced }
        if expiredCount > 0 { return nil }
        if let days = nearest?.daysUntilExpiry, days <= 7 { return .worry }
        return nil
    }

    @ObservedObject private var moments = SpoonMoments.shared
    /// Корень Главной на экране (не закрыт экраном, открытым из неё, и выбрана её вкладка).
    @State private var homeVisible = false

    /// Поверх приложения открыт лист или полноэкранный экран (например, лист добавления).
    private static var isCovered: Bool {
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?.rootViewController
        guard let presented = root?.presentedViewController else { return false }
        return !presented.isBeingDismissed
    }

    /// Ждём, пока Главную действительно видно, и только тогда запускаем 6 секунд всплеска.
    @MainActor
    private func startPendingMoment() async {
        while moments.pending != nil, !Task.isCancelled {
            if homeVisible, !Self.isCovered {
                moments.start()
                return
            }
            try? await Task.sleep(for: .milliseconds(400))
        }
    }

    private func greetingWithOrb(_ text: String, size: CGFloat, orb: CGFloat, showsOrb: Bool) -> some View {
        HStack(spacing: 6) {
            greetingLine(text, size: size)
                .foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            if showsOrb {
                MoodOrb(mood: mood, size: orb, isSad: expiredCount > 0, emotion: spoonEmotion,
                        still: (SpoonEmotion.forced != nil || SpoonProp.forced != nil) && !SpoonEmotion.forcedIsLive,
                        prop: SpoonProp.forced)
                    .reportsSpoonCenter(in: "homeHeader")
            }
        }
        .frame(minHeight: 44)
    }

    private func greetingLine(_ text: String, size: CGFloat) -> some View {
        Text(text)
            // Всегда шрифт заголовка (Font.app ниже 28 pt переключился бы на основной).
            .font(Font(Self.greetingFont(size)))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var quickActions: some View {
        // Вариант A: три одинаковые компактные кнопки, вход в календарь — третьей.
        HStack(spacing: 10) {
            QuickActionButton(title: "Отметить", icon: "checkmark", tint: .mint, compact: true) { picker = .used }
            QuickActionButton(title: "Заметка", icon: "square.and.pencil", tint: .aqua, compact: true) { showAddNote = true }
            QuickActionButton(title: "Календарь", icon: "calendar", tint: .lavender, compact: true) { showCalendar = true }
        }
        // QA M9: три равные кнопки и при AX5 — потолок размера вместо кнопки во всю ширину.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

// MARK: - Главная: блоки

/// Фон карточки ближайшего срока: «Аква-гель» на 70%, одинаковый днём и ночью (решение 30.12).
struct ExpiryGelBackground: View {

    var body: some View {
        ZStack {
            Color.bloomCard
            texture("cover-aqua-gel.jpg", zoom: 1.7).opacity(0.7)
        }
    }

    private func texture(_ name: String, zoom: CGFloat) -> some View {
        ArtImage(name: name)
            .scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .scaleEffect(zoom)
    }
}

private struct NearestExpiryTile: View {
    let product: Product?
    var expiredCount = 0

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if scheme == .light || DarkTheme.graphite {
                // 27.12: белая карточка с текстурой геля поверх (центр картинки, 70%), текст тёмный.
                // Ночью карточка та же, светлая: тёмный текст на светлом геле.
                let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
                tileContent
                    .foregroundStyle(Color.bloomInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        ExpiryGelBackground()
                        .accessibilityHidden(true)
                    }
                    .clipShape(shape)
                    .contentShape(shape)
                    .overlay(shape.strokeBorder(Color.bloomCardLine, lineWidth: 1).allowsHitTesting(false))
                    .environment(\.colorScheme, .light)
                    .bloomCardShadow()
            } else {
                // Тёмная тема: прежняя тёплая плитка без изменений.
                ShaderTile(shader: .warm, radius: 30, padding: 0, neon: true) { tileContent }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Открыть все сроки")
    }

    private var tileContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(product.map { ($0.daysUntilExpiry ?? 0) < 0 } == true ? "Просрочено" : "Ближайший срок").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                Spacer()
                if let days = product?.daysUntilExpiry, days < 0 {
                    ExpiryChip(tone: .expired, text: "Срок вышел")
                } else if let days = product?.daysUntilExpiry, days <= 7 {
                    ExpiryChip(tone: .soon, text: days == 0 ? "Сегодня" : "Срочно")
                }
            }
            .frame(height: 28)

            if let product, let days = product.daysUntilExpiry, days < 0 {
                // Просрочено: сколько дней назад вышел срок и что это за средство.
                HStack(alignment: .bottom, spacing: 10) {
                    DotNumber(text: "\(-days)", size: -days > 99 ? 54 : 70)
                    Text("\(BloomFormat.days(-days)) назад")
                        .font(.app(size: 17, weight: .semibold))
                        .padding(.bottom, -3)
                }
                .padding(.top, 14)
                (Text(product.displayName).font(.app(size: 17, weight: .semibold))
                 + Text(product.brand.isEmpty ? "" : " · \(product.brand)").font(.app(size: 15))
                    .foregroundColor(Color.bloomAuraText))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 18)
                Spacer(minLength: 12)
                TickRuler(mark: 1)
            } else if let product, let days = product.daysUntilExpiry {
                HStack(alignment: .bottom, spacing: 10) {
                    DotNumber(text: "\(days)", size: days > 99 ? 54 : 70)
                    Text(days == 0 ? "сегодня" : BloomFormat.days(days))
                        .font(.app(size: 17, weight: .semibold))
                        .padding(.bottom, -3)
                }
                .padding(.top, 14)
                (Text(product.displayName).font(.app(size: 17, weight: .semibold))
                 + Text(product.brand.isEmpty ? "" : " · \(product.brand)").font(.app(size: 15))
                    .foregroundColor(Color.bloomAuraText))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 18)
                Spacer(minLength: 12)
                TickRuler(mark: 1 - min(Double(days) / 30, 1))
            } else if expiredCount > 0 {
                // Впереди сроков нет, но есть вышедшие — так и говорим.
                HStack(alignment: .bottom, spacing: 10) {
                    DotNumber(text: "\(expiredCount)", size: 70)
                    Text("срок вышел").font(.app(size: 17, weight: .semibold)).padding(.bottom, -3)
                }
                .padding(.top, 14)
                Text("Пора разобрать").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                    .padding(.top, 18)
                Spacer(minLength: 12)
                TickRuler(mark: 1)
            } else {
                Text("Сроков рядом нет")
                    .font(.app(size: 17, weight: .semibold))
                    .padding(.top, 20)
                Spacer(minLength: 12)
                TickRuler(mark: 0)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .frame(height: 224, alignment: .top)
    }

    private var accessibilityText: String {
        if product == nil, expiredCount > 0 { return "Срок вышел у \(BloomFormat.products(expiredCount))" }
        guard let product, let days = product.daysUntilExpiry else { return "Сроков рядом нет" }
        if days < 0 { return "Срок вышел \(-days) \(BloomFormat.days(-days)) назад: \(product.displayName)" }
        return "Ближайший срок: через \(days) \(BloomFormat.days(days)), \(product.displayName)"
    }
}

private struct QuickActionButton: View {
    let title: String
    let icon: String
    let tint: BloomTint
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if compact {
                VStack(spacing: 8) {
                    SoftIcon(systemName: icon, tint: tint, size: 36)
                    // QA run 8, B7: при крупном шрифте подпись сжимается, а не обрезается.
                    Text(title)
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 4)
                }
                .frame(maxWidth: .infinity, minHeight: 84)
                .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .bloomCardShadow()
                .contentShape(RoundedRectangle(cornerRadius: 22))
            } else {
            HStack(spacing: 8) {
                SoftIcon(systemName: icon, tint: tint, size: 32)
                Text(title)
                    .font(.app(size: 14, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .bloomCardShadow()
            .contentShape(RoundedRectangle(cornerRadius: 22))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title.replacingOccurrences(of: "\n", with: " "))
    }
}

/// Короткий текст срока для строк: «5 дн», «Сегодня», «Срок вышел».
func bloomDaysText(_ p: Product) -> String {
    guard let d = p.daysUntilExpiry else { return "" }
    if d < 0 { return "Срок вышел" }
    if d == 0 { return "Сегодня" }
    return "\(d) дн"
}

/// Строка средства в белой карточке: фото-место 44, название, бренд, чип.
struct BloomProductLine: View {
    let product: Product
    private var isExpired: Bool { (product.daysUntilExpiry ?? 0) < 0 }
    var body: some View {
        HStack(spacing: 14) {
            ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 14)
            VStack(alignment: .leading, spacing: 0) {
                // Длинное название переносится на вторую строку, а не обрезается.
                Text(product.displayName)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if isExpired {
                    // Ревью r10: «Срок вышел» — строкой под названием, а не чипом, который выдавливал название на 2 строки.
                    (Text("Срок вышел").foregroundColor(Color.bloomExpText)
                     + Text(product.brand.isEmpty ? "" : " · \(product.brand)").foregroundColor(Color.bloomMuted))
                        .font(.app(size: 15)).lineLimit(2).minimumScaleFactor(0.8)
                } else if !product.brand.isEmpty || !product.activeMarks.isEmpty {
                    // r14: значки — маленькими цветными кружками после бренда.
                    // Крупный шрифт: если бренд со значками не помещаются в строку, значки уходят ниже,
                    // а бренд не обрезается (QA run-6, W4).
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) {
                            if !product.brand.isEmpty {
                                Text(product.brand).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                            }
                            LineMarks(product: product)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            if !product.brand.isEmpty {
                                Text(product.brand).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                    .lineLimit(2).minimumScaleFactor(0.8)
                            }
                            LineMarks(product: product)
                        }
                    }
                }
            }
            Spacer(minLength: 8)
            if !isExpired {
                ExpiryChip(tone: product.expiryTone, text: bloomDaysText(product))
                    .fixedSize()
            }
        }
        .padding(.vertical, 8)
        .frame(minHeight: 68)
        .contentShape(Rectangle())
    }
}

enum AttentionSummary {
    /// Сколько средств «Требуют внимания» показываем строками; больше — одна плашка (20.12).
    static let inlineLimit = 2

    static func sorted(_ products: [Product]) -> [Product] {
        products.filter { $0.state.isActive && ($0.daysUntilExpiry ?? 99) <= 30 }
            .sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    /// «Истекает срок у 3 средств», «у 21 средства».
    static func title(_ n: Int) -> String {
        let word = (abs(n) % 10 == 1 && abs(n) % 100 != 11) ? "средства" : "средств"
        return "Истекает срок у\u{00A0}\(n)\u{00A0}\(word)"
    }
}

/// Одна плашка вместо длинного списка: «Истекает срок у N средств» → лист по срочности.
private struct AttentionGel: View {
    private static let image = UIImage(named: "cover-aqua-gel.jpg")
        ?? Bundle.main.path(forResource: "cover-aqua-gel", ofType: "jpg", inDirectory: "Art").flatMap(UIImage.init(contentsOfFile:))
        ?? Bundle.main.path(forResource: "cover-aqua-gel", ofType: "jpg").flatMap(UIImage.init(contentsOfFile:))

    /// r47: тот же гель, что на карточке срока, одинаковый днём и ночью; под ним белое, поэтому текст всегда тёмный.
    var body: some View {
        Color.white.overlay {
            if let image = Self.image { Image(uiImage: image).resizable().scaledToFill().opacity(0.7) }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private struct AttentionSummaryCard: View {
    let products: [Product]
    @State private var showsList = ProcessInfo.processInfo.arguments.contains("-attention-sheet")

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Требуют внимания")
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            Button { showsList = true } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().fill(Color.white.opacity(0.85)).frame(width: 44, height: 44)
                        Text("\(products.count)")
                            .font(.app(size: 17, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x16141C))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(AttentionSummary.title(products.count))
                            .font(.app(size: 17, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x16141C))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Нажмите, чтобы посмотреть")
                            .font(.app(size: 15))
                            .foregroundStyle(Color(hex: 0x16141C, opacity: 0.7))
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").accessibilityHidden(true)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x16141C, opacity: 0.6))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(minHeight: 72)
                .background(AttentionGel())
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .bloomCardShadow()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Откроет список по срочности")
            .accessibilityIdentifier("attention-summary")
        }
        .sheet(isPresented: $showsList) { AttentionListSheet(products: products) }
    }
}

/// Лист «Истекает срок»: сначала давно вышедшие, потом ближайшие; строка ведёт в карточку.
private struct AttentionListSheet: View {
    let products: [Product]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(AttentionSummary.title(products.count))
                            .font(.app(size: 24, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 8)
                        RoundIconButton(systemName: "xmark", label: "Закрыть") { dismiss() }
                    }
                    Text("Сначала то, что истекло или истекает раньше")
                        .font(.app(size: 15))
                        .foregroundStyle(Color.bloomMuted)
                        .padding(.top, 6)
                    VStack(spacing: 0) {
                        ForEach(Array(products.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                            NavigationLink(destination: ProductDetailView(product: p)) {
                                BloomProductLine(product: p)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .bloomCardShadow()
                    .padding(.top, 18)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .background { BloomBackground() }
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct AttentionCard: View {
    let products: [Product]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Требуют внимания")
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink(destination: ExpiringProductsView()) {
                    Text("Все")
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                        .frame(minWidth: 44, minHeight: 32, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Все сроки")
            }
            VStack(spacing: 0) {
                ForEach(Array(products.enumerated()), id: \.element.id) { i, p in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                    NavigationLink(destination: ProductDetailView(product: p)) {
                        BloomProductLine(product: p)
                    }
                    .buttonStyle(.plain)
                    .productContextMenu(p)
                }
            }
            .padding(.horizontal, 16)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
    }
}

/// Выбор средства для быстрых действий главной.
private enum QuickPick: String, Identifiable {
    case used, finished
    var id: String { rawValue }
}

private struct ProductPickSheet: View {
    let kind: QuickPick
    let products: [Product]
    @State private var confirmOpen: Product?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if products.isEmpty {
                        Text("Полка пуста")
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }
                    ForEach(Array(products.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                        Button { pick(p) } label: {
                            HStack(spacing: 12) {
                                ProductThumb(product: p, size: CGSize(width: 44, height: 44), radius: 14)
                                Text(p.displayName)
                                    .font(.app(size: 17, weight: .semibold))
                                    .foregroundStyle(Color.bloomInk)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                if kind == .used, p.usedToday {
                                    // Галочка «Использовано» — мята (ночью лайм).
                                    Image(systemName: "checkmark").accessibilityHidden(true).font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Color.bloomAccentText)
                                        .frame(width: 28, height: 28)
                                        .background(Color.bloomAccent, in: Circle())
                                }
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(kind == .used && p.usedToday ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .background { BloomBackground() }
            .alert("Открыть сегодня и отметить?",
                   isPresented: Binding(get: { confirmOpen != nil }, set: { if !$0 { confirmOpen = nil } }),
                   presenting: confirmOpen) { p in
                Button("Открыть и отметить") {
                    p.markUsedWithUndo()
                    confirmOpen = nil
                    dismiss()
                }
                Button("Не сейчас", role: .cancel) { confirmOpen = nil }
            } message: { _ in
                Text("Средство ещё не вскрыто. Дата вскрытия станет сегодняшней: от неё считается срок.")
            }
            .navigationTitle(kind == .used ? "Отметить" : "Закончилось")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private func pick(_ p: Product) {
        switch kind {
        case .used:
            // Вопрос QA 2: повторное нажатие на отмеченное — снять сегодняшнюю отметку (с плашкой «Отменить»).
            if p.usedToday {
                p.unmarkUsedWithUndo(on: .now)
            } else if p.usageWillOpen {
                // 1.2 (19): «Новое» — сначала вопрос, иначе срок посчитается от случайного нажатия.
                confirmOpen = p
                return
            } else {
                p.markUsedWithUndo()
            }
        case .finished:
            // «Закончилось» → «Обновить»: купить снова одним нажатием, иначе через срок — в архив.
            let context = modelContext
            withAnimation(.snappy) {
                p.finishWithUndo { CelebrationCenter.shared.archived(total: Lifecycle.usedUpTotal(context: context)) }
            }
            try? modelContext.save()
        }
        dismiss()
    }
}

private struct WelcomeCard: View {
    let addAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            TravelOrb(size: 92)
                .frame(maxWidth: .infinity)
                .frame(height: 120)
            Text("Полка пока пуста")
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
            Button("Добавить средство", action: addAction)
                .buttonStyle(BloomPrimaryButtonStyle())
        }
        .bloomCard(radius: 28, padding: 20)
    }
}

// MARK: - Сроки годности

struct ExpiringProductsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var allProducts: [Product]
    @State private var showNotifications = false

    init() {}
    /// Совместимость со старым вызовом: список всё равно берётся из базы.
    init(products: [Product]) {}

    private var active: [Product] { allProducts.filter { $0.state.isActive } }

    private func byDays(_ items: [Product]) -> [Product] {
        items.sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    private var thisWeek: [Product] {
        byDays(active.filter { guard let d = $0.daysUntilExpiry else { return false }; return d >= 0 && d <= 7 })
    }
    private var thisMonth: [Product] {
        byDays(active.filter { guard let d = $0.daysUntilExpiry else { return false }; return d > 7 && d <= 30 })
    }
    /// Сначала недавно вышедшие.
    private var overdue: [Product] {
        byDays(active.filter { ($0.daysUntilExpiry ?? 0) < 0 }).reversed()
    }
    private var soon: [Product] { thisWeek + thisMonth }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: "Назад") { dismiss() }
                    Spacer()
                    RoundIconButton(systemName: "bell", label: "Напоминания") { showNotifications = true }
                    ProfileHeaderButton()
                }
                .padding(.top, 4)
                Text("Требуют внимания")
                    .font(.app(size: 34, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 16)

                summary.padding(.top, 20)

                if !overdue.isEmpty { group("Пора разобрать", overdue, row: overdueRow) }
                // Ревью r10: не «Эта неделя / В этом месяце» — 11 января в декабре не «этот месяц».
                if !thisWeek.isEmpty { group("В ближайшие 7 дней", thisWeek, row: plainRow) }
                if !thisMonth.isEmpty { group("В ближайшие 30 дней", thisMonth, row: plainRow) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BloomInsets.tabBar)
        }
        .scrollIndicators(.hidden)
        .background { BloomBackground() }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showNotifications) { NotificationsView() }
    }

    private var summary: some View {
        ShaderTile(shader: .warm, radius: 30, padding: 0, neon: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Скоро истекают").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                    Spacer()
                    if !thisWeek.isEmpty { ExpiryChip(tone: .soon, text: "срочно · \(thisWeek.count)") }
                }
                .frame(height: 28)
                if soon.isEmpty {
                    Text("Ближайший месяц чисто")
                        .font(.app(size: 17, weight: .semibold))
                        .padding(.top, 20)
                } else {
                    HStack(alignment: .bottom, spacing: 10) {
                        DotNumber(text: "\(soon.count)", size: 56)
                        Text(BloomFormat.plural(soon.count, "средство", "средства", "средств"))
                            .font(.app(size: 17, weight: .semibold))
                            .padding(.bottom, -3)
                    }
                    .padding(.top, 12)
                    if let date = soon.first?.effectiveExpiry {
                        Text("ближайший срок \(BloomFormat.dayMonth(date))")
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomAuraText)
                            .lineLimit(1)
                            .padding(.top, 12)
                    }
                }
                Spacer(minLength: 12)
                TickRuler(mark: nearestMark)
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 18)
            .frame(height: 196, alignment: .topLeading)
        }
        .accessibilityElement(children: .combine)
    }

    private var nearestMark: Double {
        guard let d = soon.first?.daysUntilExpiry else { return 0 }
        return 1 - min(Double(d) / 30, 1)
    }

    private func group<Row: View>(_ title: String, _ items: [Product], row: @escaping (Product) -> Row) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, p in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                    row(p)
                }
            }
            .padding(.horizontal, 16)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
        .padding(.top, 28)
    }

    private func plainRow(_ p: Product) -> some View {
        NavigationLink(destination: ProductDetailView(product: p)) {
            BloomProductLine(product: p)
        }
        .buttonStyle(.plain)
        .productContextMenu(p)
    }

    private func overdueRow(_ p: Product) -> some View {
        HStack(spacing: 12) {
            NavigationLink(destination: ProductDetailView(product: p)) {
                HStack(spacing: 14) {
                    ProductThumb(product: p, size: CGSize(width: 44, height: 44), radius: 14)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(1)
                        Text(p.effectiveExpiry.map { "Срок вышел \(BloomFormat.dayMonthShort($0))" } ?? "Срок вышел")
                            .font(.app(size: 15)).foregroundStyle(Color.bloomExpText).lineLimit(2)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                Button("Закончилось", systemImage: "checkmark.circle") { finish(p) }
                Button("Выбросить", systemImage: "trash") { discard(p) }
            } label: {
                Text("Убрать")
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomOnAction)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background(Color.bloomAction, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Убрать \(p.displayName)")
        }
        .frame(minHeight: 68)
    }

    private func finish(_ p: Product) {
        withAnimation(.snappy) { p.finishWithUndo() }
    }

    private func discard(_ p: Product) {
        withAnimation(.snappy) { p.discardWithUndo() }
    }
}
