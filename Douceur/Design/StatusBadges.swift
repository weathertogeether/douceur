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

    static let mint = MarkPalette(soft: Color(hex: 0xE3F6EA), ink: Color(hex: 0x2F8A55))
    static let peach = MarkPalette(soft: Color(hex: 0xFFE9E2), ink: Color(hex: 0xD0573F))
    static let grey = MarkPalette(soft: Color(hex: 0xEEEDF2), ink: Color(hex: 0x6E6A78))
    static let rose = MarkPalette(soft: Color(hex: 0xFFE4E8), ink: Color.heartOn)
    static let violet = MarkPalette(soft: Color(hex: 0xEDE4FF), ink: Color(hex: 0x7F52D9))
    static let blue = MarkPalette(soft: Color(hex: 0xE3EBFF), ink: Color(hex: 0x4A6FD8))
    static let sky = MarkPalette(soft: Color(hex: 0xDFF2FF), ink: Color(hex: 0x2C8BC9))
    static let gold = MarkPalette(soft: Color(hex: 0xFFF1D6), ink: Color(hex: 0xC98A1B))
    static let lavender = MarkPalette(soft: Color(hex: 0xEFEAFF), ink: Color(hex: 0x6A4FD6))
    static let pink = MarkPalette(soft: Color(hex: 0xFFE4EE), ink: Color(hex: 0xD04A86))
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
        default: self = product.state.impliesOpened ? .open : .new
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
            if p.state == .permanentCare {
                p.changeState(to: p.openingDate != nil ? .open : .closed)
            } else if p.isOnShelf {
                p.changeState(to: .permanentCare)
            }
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
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: phase.icon).font(.system(size: compact ? 9 : 10, weight: .bold)).accessibilityHidden(true)
            Text(phase.title).font(.app(size: compact ? 11 : 12, weight: .semibold))
        }
        .foregroundStyle(phase.palette.ink)
        .padding(.horizontal, compact ? 7 : 8)
        .frame(height: compact ? 20 : 22)
        .background(phase.palette.soft, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Статус: \(phase.title)")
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
                PhasePill(phase: ShelfPhase(product), compact: true)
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

    var body: some View {
        let on = mark.isOn(product)
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { mark.toggle(product) }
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
