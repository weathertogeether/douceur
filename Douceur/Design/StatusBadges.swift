import SwiftUI
import SwiftData

// MARK: - r14: статусы и значки прямо в интерфейсе (сетка — вариант A, карточка — вариант B)

/// Значение отладочного аргумента `-name value` (только для снимков в симуляторе).
enum DebugArgs {
    static func value(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}

/// Пастельная пара цветов: мягкая подложка и цветной значок на ней.
struct MarkPalette {
    var soft: Color
    var ink: Color

    static let mint = MarkPalette(soft: Color(light: 0xE3F6EA, dark: 0x234032), ink: Color(light: 0x2F8A55, dark: 0x8FD9AC))
    static let peach = MarkPalette(soft: Color(light: 0xFFE9E2, dark: 0x4A302D), ink: Color(light: 0xD0573F, dark: 0xF6A493))
    static let grey = MarkPalette(soft: Color(light: 0xEEEDF2, dark: 0x302C3C), ink: Color(light: 0x6E6A78, dark: 0xB4AFC2))
    static let rose = MarkPalette(soft: Color(light: 0xFFE4E8, dark: 0x4A2A3A), ink: Color.heartOn)
    static let violet = MarkPalette(soft: Color(light: 0xEDE4FF, dark: 0x3D2C60), ink: Color(light: 0x7F52D9, dark: 0xC6A4FF))
    static let blue = MarkPalette(soft: Color(light: 0xE3EBFF, dark: 0x27355C), ink: Color(light: 0x4A6FD8, dark: 0x9DB6FF))
    static let sky = MarkPalette(soft: Color(light: 0xDFF2FF, dark: 0x1F3A4E), ink: Color(light: 0x2C8BC9, dark: 0x8CCBF2))
    static let gold = MarkPalette(soft: Color(light: 0xFFF1D6, dark: 0x4A3C1C), ink: Color(light: 0xC98A1B, dark: 0xF1C46A))
    static let lavender = MarkPalette(soft: Color(light: 0xEFEAFF, dark: 0x3A2F5C), ink: Color(light: 0x6A4FD6, dark: 0xB9A6FF))
    static let pink = MarkPalette(soft: Color(light: 0xFFE4EE, dark: 0x4A2A40), ink: Color(light: 0xD04A86, dark: 0xF59AC0))
}

/// Самолётик «Беру в поездки» — наклонён носом вверх, как на взлёте.
struct TravelGlyph: View {
    var size: CGFloat
    var color: Color
    var body: some View {
        Image(systemName: "airplane")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(color)
            .rotationEffect(.degrees(-38))
            .accessibilityHidden(true)
    }
}

// MARK: Статус: Новое · Открыто · Закончилось

enum ShelfPhase: CaseIterable, Hashable {
    case new, open, finished

    init(_ product: Product) {
        switch product.state {
        case .archived, .finished, .gone, .refill: self = .finished
        default: self = product.isUnopened ? .new : .open
        }
    }

    var title: String {
        switch self {
        case .new: "Новое"
        case .open: "Открыто"
        case .finished: "Закончилось"
        }
    }

    var icon: String {
        switch self {
        case .new: "sparkle"
        case .open: "drop.halffull"
        case .finished: "checkmark"
        }
    }

    var palette: MarkPalette {
        switch self {
        case .new: .mint
        case .open: .peach
        case .finished: .grey
        }
    }
}

// MARK: Значки

enum ProductMark: CaseIterable, Identifiable {
    /// 1.2 (19): «Постоянный уход» вернули значком (раньше был только в меню «…» → «Статус»).
    case favorite, permanent, gift, review, travel

    var id: Self { self }

    var title: String {
        switch self {
        case .favorite: "Любимое"
        case .permanent: "Постоянный уход"
        case .gift: "Подарок"
        case .review: "Обзор"
        case .travel: "В поездку"
        }
    }

    var longTitle: String {
        switch self {
        case .favorite: "Любимое"
        case .permanent: "Постоянный уход"
        case .gift: "Подарок от бренда"
        case .review: "Сделать обзор"
        case .travel: "Беру в поездки"
        }
    }

    func icon(on: Bool) -> String {
        switch self {
        case .favorite: on ? "heart.fill" : "heart"
        case .permanent: "repeat"
        case .gift: on ? "gift.fill" : "gift"
        case .review: on ? "video.fill" : "video"
        case .travel: "airplane"
        }
    }

    var palette: MarkPalette {
        switch self {
        case .favorite: .rose
        case .permanent: .gold
        case .gift: .violet
        case .review: .blue
        case .travel: .sky
        }
    }

    func isOn(_ p: Product) -> Bool {
        switch self {
        case .favorite: p.isFavorite
        case .permanent: p.state == .permanentCare
        case .gift: p.isBrandGift
        case .review: p.needsReview
        case .travel: p.isTravel
        }
    }

    func toggle(_ p: Product) {
        switch self {
        case .favorite: p.isFavorite.toggle()
        case .permanent:
            // Без вопроса — не вскрываем; вопрос «Открыть сегодня?» задают экраны (`PermanentCareToggle`).
            p.setPermanent(!(p.state == .permanentCare), openToday: false)
        case .gift: p.isBrandGift.toggle()
        case .review: p.needsReview.toggle()
        case .travel: p.isTravel.toggle()
        }
    }
}

extension Product {
    var activeMarks: [ProductMark] { ProductMark.allCases.filter { $0.isOn(self) } }
}

/// Значок значка: цветная иконка на пастельном круге.
struct MarkIcon: View {
    let mark: ProductMark
    var size: CGFloat = 24
    var on = true
    var ring = true

    var body: some View {
        let color = on ? mark.palette.ink : Color.bloomChevron
        Group {
            if mark == .travel {
                TravelGlyph(size: size * 0.46, color: color)
            } else {
                Image(systemName: mark.icon(on: on))
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(color)
            }
        }
        .frame(width: size, height: size)
        .background(on ? mark.palette.soft : Color.bloomCard, in: Circle())
        .overlay { if ring { Circle().stroke(Color.bloomCard, lineWidth: 1.5) } }
        .accessibilityLabel(mark.longTitle)
    }
}

/// Красное сердечко в белом кружке поверх фото.
struct HeartBadge: View {
    var size: CGFloat = 26
    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(Color.heartOn)
            .frame(width: size, height: size)
            .background(Color.bloomCard, in: Circle())
            .shadow(color: Color.bloomShadow.opacity(0.08), radius: 4, y: 2)
            .accessibilityLabel("Любимое")
    }
}

/// Маленькая пастельная пилюля статуса: «Новое», «Открыто», «Закончилось».
struct PhasePill: View {
    let phase: ShelfPhase
    var compact = false
    /// Выброшенное в архиве — «Выбросила» вместо «Закончилось» (QA run 10, B8).
    var discarded = false
    private var title: String { discarded && phase == .finished ? "Выброшено" : phase.title }
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: discarded && phase == .finished ? "trash" : phase.icon)
                .font(.system(size: compact ? 9 : 10, weight: .bold)).accessibilityHidden(true)
            Text(title).font(.app(size: compact ? 11 : 12, weight: .semibold))
        }
        .foregroundStyle(phase.palette.ink)
        .padding(.horizontal, compact ? 7 : 8)
        .frame(height: compact ? 20 : 22)
        .background(phase.palette.soft, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Статус: \(title)")
    }
}

// MARK: - Сетка: значки на плитке средства

/// Вариант A: статус — пилюлей в левом верхнем углу фото, сердечко — справа, остальные значки — кружками внизу фото.
struct GridMarksOverlayA: View {
    let product: Product
    var body: some View {
        ZStack {
            // Решение r14: на плитке только «Новое» и «Закончилось», «Открыто» — обычное состояние, его не показываем.
            if ShelfPhase(product) != .open {
                PhasePill(phase: ShelfPhase(product), compact: true, discarded: product.wasDiscarded)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if product.isFavorite {
                HeartBadge(size: 26)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
            let rest = product.activeMarks.filter { $0 != .favorite }
            if !rest.isEmpty {
                HStack(spacing: 4) {
                    ForEach(rest) { MarkIcon(mark: $0, size: 26) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
        .padding(7)
    }
}


/// Строка списка: значки маленькими кружками после бренда.
struct LineMarks: View {
    let product: Product
    var body: some View {
        HStack(spacing: 3) {
            ForEach(product.activeMarks) { MarkIcon(mark: $0, size: 20, ring: false) }
        }
    }
}

// MARK: - Карточка: статус и значки сразу видны




/// Чип значка с цветной иконкой (вариант B).
struct MarkChip: View {
    let mark: ProductMark
    @Bindable var product: Product
    @State private var askPermanent: Product?

    var body: some View {
        let on = mark.isOn(product)
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { mark.tap(product) { askPermanent = $0 } }
            Haptics.selection()
        } label: {
            HStack(spacing: 6) {
                if mark == .travel {
                    TravelGlyph(size: 13, color: on ? mark.palette.ink : Color.bloomChevron)
                } else {
                    Image(systemName: mark.icon(on: on))
                        .accessibilityHidden(true)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(on ? mark.palette.ink : Color.bloomChevron)
                        .symbolEffect(.bounce, value: on)
                }
                Text(mark.longTitle)
                    .font(.app(size: 15, weight: on ? .semibold : .regular))
                    .foregroundStyle(on ? Color.bloomInk : Color.bloomMuted)
            }
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background(on ? mark.palette.soft : Color.bloomCanvas, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(PermanentCareQuestion(product: $askPermanent))
        .accessibilityLabel(mark.longTitle)
        .accessibilityValue(on ? "да" : "нет")
    }
}

/// Чип статуса (вариант B): выбранный — пастельный своего цвета.
struct PhaseChip: View {
    let phase: ShelfPhase
    @Binding var selection: ShelfPhase

    var body: some View {
        let on = selection == phase
        Button {
            guard !on else { return }
            Haptics.selection()
            withAnimation(.snappy) { selection = phase }
        } label: {
            HStack(spacing: 5) {
                if on { Image(systemName: phase.icon).font(.system(size: 11, weight: .bold)).accessibilityHidden(true) }
                Text(phase.title).font(.app(size: 15, weight: on ? .semibold : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(on ? phase.palette.ink : Color.bloomMuted)
            .padding(.horizontal, 13)
            .frame(minHeight: 38)
            .background(on ? phase.palette.soft : Color.bloomCanvas, in: Capsule())
            .overlay { if on { Capsule().strokeBorder(phase.palette.ink.opacity(0.35), lineWidth: 1) } }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(phase.title)
        .accessibilityHint("Статус средства")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Вариант B: одна белая карточка «Статус» + «Значки» сразу под названием; сердечко — здесь, в шапке его нет.
struct CardMarksB: View {
    @Bindable var product: Product
    @Binding var phase: ShelfPhase
    @Query private var customBadges: [CustomBadge]

    private var activeCustomBadges: [CustomBadge] {
        customBadges.filter { product.customBadgeIDs.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Статус").font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomMuted)
            HStack(spacing: 8) {
                ForEach(ShelfPhase.allCases, id: \.self) { PhaseChip(phase: $0, selection: $phase) }
            }
            Text("Значки").font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomMuted)
                .padding(.top, 6)
            FlowChips(spacing: 8) {
                ForEach(ProductMark.allCases) { MarkChip(mark: $0, product: product) }
                // Свои значки (Pro): включённые видны тут же, нажатие снимает.
                ForEach(activeCustomBadges) { badge in
                    BadgeChip(title: badge.title, icon: badge.systemImage, tint: .lavender, isOn: true) {
                        product.customBadgeIDs.removeAll { $0 == badge.id }
                    }
                    .accessibilityHint("Снять значок")
                }
                NavigationLink(destination: CustomBadgesView(product: product)) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .bold))
                        Text("Свой").font(.app(size: 15, weight: .medium))
                        if !ProAccess.isPro { ProTag() }
                    }
                    .foregroundStyle(Color.bloomMuted)
                    .padding(.horizontal, 13)
                    .frame(height: 38)
                    .overlay(Capsule().strokeBorder(Color.bloomChevron.opacity(0.6),
                                                    style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomCard(radius: 24, padding: 16)
    }
}


// MARK: «Постоянный уход» (QA X1)

extension Product {
    /// Включить/выключить «Постоянный уход». `openToday` — вскрыть сегодня (только если ещё не вскрыто).
    /// Снятие значка откатывает вскрытие, которое поставили вместе с ним.
    func setPermanent(_ on: Bool, openToday: Bool) {
        if on {
            guard isOnShelf else { return }
            state = .permanentCare
            if openToday, openingDate == nil {
                openingDate = .now
                permanentOpenedDay = Calendar.current.startOfDay(for: .now)
                reminderAnchorAt = .now
            }
        } else {
            guard state == .permanentCare else { return }
            if let day = permanentOpenedDay, let opened = openingDate, Calendar.current.isDate(opened, inSameDayAs: day) {
                openingDate = nil
            }
            permanentOpenedDay = nil
            state = openingDate != nil ? .open : .closed
        }
    }

    /// То же с плашкой «Отменить».
    @MainActor
    func setPermanentWithUndo(_ on: Bool, openToday: Bool) {
        let savedState = state, opened = openingDate, day = permanentOpenedDay, anchor = reminderAnchorAt
        setPermanent(on, openToday: openToday)
        try? modelContext?.save()
        if let context = modelContext { ExpiryReminders.shared.scheduleSoon(context: context) }
        let message = on ? (openToday ? "Постоянный уход · открыто сегодня" : "Постоянный уход") : "Постоянный уход снят"
        UndoCenter.shared.offer(message) { [weak self] in
            guard let self else { return }
            self.state = savedState
            self.openingDate = opened
            self.permanentOpenedDay = day
            self.reminderAnchorAt = anchor
            try? self.modelContext?.save()
            if let context = self.modelContext { ExpiryReminders.shared.scheduleSoon(context: context) }
        }
    }
}

/// Вопрос при включении «Постоянного ухода» на невскрытом средстве: явные «Открыть сегодня» / «Не вскрывать».
struct PermanentCareQuestion: ViewModifier {
    @Binding var product: Product?

    func body(content: Content) -> some View {
        content.alert("Открыть сегодня?",
                      isPresented: Binding(get: { product != nil }, set: { if !$0 { product = nil } }),
                      presenting: product) { p in
            Button("Открыть сегодня") { withAnimation(.snappy) { p.setPermanentWithUndo(true, openToday: true) }; product = nil }
            Button("Не вскрывать") { withAnimation(.snappy) { p.setPermanentWithUndo(true, openToday: false) }; product = nil }
            Button("Не сейчас", role: .cancel) { product = nil }
        } message: { _ in
            Text("Средство ещё не вскрыто. Если открыть сегодня, срок после вскрытия начнёт считаться с сегодняшнего дня.")
        }
    }
}

extension ProductMark {
    /// Нажатие на значок: у «Постоянного ухода» на невскрытом — сначала вопрос (`ask`), остальные — сразу, с «Отменить» у снятия.
    @MainActor
    func tap(_ p: Product, ask: (Product) -> Void) {
        if self == .permanent {
            if isOn(p) {
                p.setPermanentWithUndo(false, openToday: false)
            } else if p.openingDate == nil {
                ask(p)
            } else {
                p.setPermanentWithUndo(true, openToday: false)
            }
            return
        }
        toggle(p)
    }
}


/// «Сделать снова невскрытым?» — перед сменой «Открыто → Новое» (QA run 9, B2).
/// «Выбросила» у средства на полке (20.12, r22): сначала вопрос, после — «Отменить»;
/// из архива можно «Вернуть на полку». В статистике — «выбросила», не «до дна».
struct DiscardQuestion: ViewModifier {
    @Binding var isPresented: Bool
    let product: Product
    var onConfirm: () -> Void

    func body(content: Content) -> some View {
        content.alert("Выбросить «\(Lifecycle.short(product.displayName))»?", isPresented: $isPresented) {
            Button("Выбросить", role: .destructive) { onConfirm() }
            Button("Не сейчас", role: .cancel) {}
        } message: {
            Text("Средство уйдёт в архив и не засчитается как «до дна».")
        }
    }
}

struct ResetOpeningQuestion: ViewModifier {
    @Binding var target: ProductState?
    let product: Product
    var onConfirm: (ProductState) -> Void

    func body(content: Content) -> some View {
        content.alert("Сделать снова невскрытым?",
                      isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }),
                      presenting: target) { state in
            Button("Сделать невскрытым", role: .destructive) { onConfirm(state) }
            Button("Не сейчас", role: .cancel) {}
        } message: { _ in
            Text("Дата вскрытия будет убрана.")
        }
    }
}
