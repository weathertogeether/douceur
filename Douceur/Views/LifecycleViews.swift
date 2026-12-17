import SwiftUI
import SwiftData

// Экраны и детали жизненного цикла: «Сколько осталось», «Купила снова», «Обновить», лимит бесплатной версии.

// MARK: - Сколько осталось

/// Яркий ползунок 0–100 % с шагом 5: заливка — градиент ауры (коралл → розовый → сирень), белая ручка.
struct RemainingSlider: View {
    @Binding var value: Int
    var onRelease: (Int) -> Void = { _ in }

    static let gradient = LinearGradient(colors: [Color(hex: 0xFF6A4D), Color(hex: 0xFF6FA0), Color(hex: 0xAA82FF)],
                                         startPoint: .leading, endPoint: .trailing)

    private let knob: CGFloat = 28

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let travel = max(width - knob, 1)
            let x = travel * CGFloat(value) / 100
            ZStack(alignment: .leading) {
                Capsule().fill(Color.bloomInk.opacity(0.07)).frame(height: 12)
                Capsule().fill(Self.gradient)
                    .frame(width: max(x + knob / 2, 12), height: 12)
                    .shadow(color: Color(hex: 0xFF6FA0).opacity(0.35), radius: 6, y: 2)
                Circle().fill(Color.white)
                    .frame(width: knob, height: knob)
                    .shadow(color: Color(hex: 0x1E1932).opacity(0.18), radius: 5, y: 2)
                    .overlay(Circle().stroke(Color.white, lineWidth: 1))
                    .offset(x: x)
            }
            .frame(height: 44)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        let raw = Double((g.location.x - knob / 2) / travel) * 100
                        let stepped = min(max(Int((raw / 5).rounded()) * 5, 0), 100)
                        if stepped != value {
                            value = stepped
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                    }
                    .onEnded { _ in onRelease(value) }
            )
        }
        .frame(height: 44)
        .accessibilityElement()
        .accessibilityLabel("Сколько осталось")
        .accessibilityValue("\(value) %")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + 5, 100)
            case .decrement: value = max(value - 5, 0)
            @unknown default: break
            }
            onRelease(value)
        }
    }
}

/// Маленькая плашка «45 %» с полоской — поверх фото на плитке средства.
struct RemainingPill: View {
    var percent: Int
    var body: some View {
        HStack(spacing: 6) {
            ZStack(alignment: .leading) {
                Capsule().fill(Color.bloomInk.opacity(0.1))
                Capsule().fill(RemainingSlider.gradient).frame(width: max(28 * CGFloat(percent) / 100, 4))
            }
            .frame(width: 28, height: 5)
            Text("\(percent)%").font(.app(size: 12, weight: .semibold)).foregroundStyle(Color.bloomInk)
        }
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(Color.white.opacity(0.92), in: Capsule())
        .accessibilityElement()
        .accessibilityLabel("Осталось \(percent) процентов")
    }
}

// MARK: - Купила снова

/// Та же карточка, новые даты: дата покупки (сегодня) и, если хочется, новый срок годности.
struct BuyAgainSheet: View {
    @Bindable var product: Product
    var onDone: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var purchaseDate = Calendar.current.startOfDay(for: .now)
    @State private var expiry: Date?
    @State private var editsExpiry = false
    @State private var showsLimit = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            BloomSheetHeader(title: "Купила снова", doneTitle: "На полку") { confirm() }

            HStack(spacing: 12) {
                ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(product.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .lineLimit(1)
                    Text("\(product.packCount + 1)-я упаковка").font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                }
                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                HStack {
                    Text("Дата покупки").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer()
                    DatePicker("Дата покупки", selection: $purchaseDate, in: ...Date.now, displayedComponents: .date)
                        .labelsHidden().tint(Color.bloomInk)
                }
                .frame(minHeight: 54)
                Rectangle().fill(Color.bloomLine).frame(height: 1)
                HStack {
                    Text("Годен до").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer()
                    if let expiryBinding {
                        DatePicker("Годен до", selection: expiryBinding, displayedComponents: .date)
                            .labelsHidden().tint(Color.bloomInk)
                        Button { withAnimation(.snappy) { expiry = nil } } label: {
                            Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Color.bloomMuted)
                                .frame(width: 32, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Убрать срок")
                    } else {
                        Button {
                            withAnimation(.snappy) {
                                expiry = Calendar.current.date(byAdding: .year, value: 1, to: purchaseDate)
                            }
                        } label: {
                            Text("Указать").font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(minHeight: 54)
            }
            .padding(.horizontal, 16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            Text("Оценки, оттенок, фото и любимое останутся. Вскрытие обнулится.")
                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                .padding(.horizontal, 4)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .background(BloomBackground())
        .presentationDetents([.medium])
        .presentationCornerRadius(32)
        .sheet(isPresented: $showsLimit) {
            ProLimitSheet(typeTitle: product.category.title)
        }
    }

    private var expiryBinding: Binding<Date>? {
        guard expiry != nil else { return nil }
        return Binding(get: { expiry ?? .now }, set: { expiry = $0 })
    }

    private func confirm() {
        // Вернуть на полку — тоже добавить: без Pro не больше 5 в типе.
        guard Lifecycle.canAdd(key: product.limitKey, context: modelContext, excluding: product) else {
            showsLimit = true
            return
        }
        withAnimation(.snappy) { product.buyAgain(purchaseDate: purchaseDate, expiry: expiry) }
        try? modelContext.save()
        ExpiryReminders.shared.scheduleSoon(context: modelContext)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onDone()
        dismiss()
    }
}

// MARK: - Обновить

/// Строка «Обновить»: фото, название, когда закончилось и когда уйдёт в архив, кнопка «Купила снова».
struct RefillRow: View {
    let product: Product
    var onBuyAgain: () -> Void
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(destination: ProductDetailView(product: product)) {
                HStack(spacing: 12) {
                    ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 14)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(product.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(subtitle).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: onBuyAgain) {
                Text("Купила снова")
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(Color.bloomInk, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Купила снова: \(product.displayName)")
        }
        .frame(minHeight: 64)
        .contextMenu {
            Button("Выбросила", systemImage: "trash") {
                withAnimation(.snappy) { product.discardWithUndo() }
                try? modelContext.save()
            }
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let finished = product.finishedAt { parts.append("закончилось \(BloomFormat.dayMonthShort(finished))") }
        if let left = product.daysUntilAutoArchive {
            parts.append(left == 0 ? "в архив сегодня" : "в архив через \(left) дн")
        }
        return parts.isEmpty ? "Закончилось" : parts.joined(separator: " · ").capitalizedFirst
    }
}

extension Product {
    /// «Обновить», недавно закончившиеся сверху.
    static func refillSorted(_ products: [Product]) -> [Product] {
        products.filter { $0.state == .refill }
            .sorted { ($0.finishedAt ?? .distantPast) > ($1.finishedAt ?? .distantPast) }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// «Обновить»: всё, что закончилось. Купила снова — карточка вернётся на полку; иначе через срок уйдёт в архив.
struct RefillListView: View {
    @Query private var products: [Product]
    @State private var buyAgain: Product?

    private var refill: [Product] { Product.refillSorted(products) }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { ShelfBackButton(); Spacer() }.padding(.top, 4)
                    BloomTitle(title: "Обновить", subtitle: subtitle).padding(.top, 14)
                    if refill.isEmpty {
                        QuietEmptyState(title: "Всё на месте", message: "Сюда попадает то, что закончилось")
                            .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .padding(.top, 18)
                    } else {
                        ShelfCard {
                            ForEach(Array(refill.enumerated()), id: \.element.id) { i, p in
                                if i > 0 { ShelfDivider() }
                                RefillRow(product: p) { buyAgain = p }
                            }
                        }
                        .padding(.top, 18)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $buyAgain) { BuyAgainSheet(product: $0) }
    }

    private var subtitle: String {
        guard let days = Lifecycle.refillDays else { return "Купить снова?" }
        return "Купить снова? Через \(Lifecycle.refillTitle(days).lowercased()) — в архив"
    }
}

/// Блок главной «Пора обновить · N» — только когда есть что обновить. Компактный: до двух строк.
struct RefillHomeBlock: View {
    let products: [Product]
    @State private var buyAgain: Product?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Пора обновить · \(products.count)")
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if products.count > 2 {
                    NavigationLink(destination: RefillListView()) {
                        Text("Все").font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                            .frame(minWidth: 44, minHeight: 32, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            VStack(spacing: 0) {
                ForEach(Array(products.prefix(2).enumerated()), id: \.element.id) { i, p in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                    RefillRow(product: p) { buyAgain = p }
                }
            }
            .padding(.horizontal, 16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
        .sheet(item: $buyAgain) { BuyAgainSheet(product: $0) }
    }
}

// MARK: - Лимит бесплатной версии

/// Мягкий лист «В этом типе уже 5 средств»: что даёт Pro, чёрная кнопка и «Не сейчас». Ничего не блокирует.
struct ProLimitSheet: View {
    var typeTitle: String
    @Environment(\.dismiss) private var dismiss
    @State private var showsPro = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShaderTile(shader: .lilac, radius: 30, padding: 22, neon: true) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .bottom, spacing: 10) {
                        DotNumber(text: "\(Lifecycle.freeLimit)", size: 56)
                        Text("из \(Lifecycle.freeLimit)").font(.app(size: 17, weight: .semibold)).padding(.bottom, -3)
                        Spacer()
                        TravelOrb(size: 64)
                    }
                    Text("«\(typeTitle)» — уже \(Lifecycle.freeLimit) средств")
                        .font(.display(size: 24))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Бесплатно в одном типе — до \(Lifecycle.freeLimit). С Pro полка без ограничений. Всё, что уже есть, остаётся с вами.")
                        .font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 24)

            VStack(alignment: .leading, spacing: 10) {
                point("Без ограничений на полке")
                point("Напоминания о сроках")
                point("История упаковок и срок «Обновить»")
                point("Свои разделы, подкатегории и значки")
            }
            .padding(.top, 20)
            .padding(.horizontal, 4)

            Spacer(minLength: 16)

            Button("Подробнее о Pro") { showsPro = true }
                .buttonStyle(BloomPrimaryButtonStyle())
            Button { dismiss() } label: {
                Text("Не сейчас").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomMuted)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(BloomBackground())
        .presentationDetents([.large])
        .presentationCornerRadius(32)
        .sheet(isPresented: $showsPro) { ProInfoView() }
    }

    private func point(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .frame(width: 24, height: 24)
                .background(BloomTint.lavender.soft, in: Circle())
            Text(text).font(.app(size: 15, weight: .medium))
        }
        .foregroundStyle(Color.bloomInk)
    }
}

// MARK: - Источник: Куплено / Подарок

/// Компактный переключатель из двух вариантов (подарок — в том числе PR-рассылка от бренда).
struct SourceSegmented: View {
    @Binding var isGift: Bool

    var body: some View {
        HStack(spacing: 2) {
            option("Куплено", selected: !isGift) { isGift = false }
            option("Подарок", selected: isGift) { isGift = true }
        }
        .accessibilityElement(children: .contain)
        .padding(3)
        .background(Color.bloomCanvas, in: Capsule())
    }

    private func option(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Text(title)
                .font(.app(size: 13, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? Color.bloomInk : Color.bloomMuted)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(selected ? Color.white : .clear, in: Capsule())
                .shadow(color: selected ? Color(hex: 0x1E1932).opacity(0.08) : .clear, radius: 3, y: 1)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - В поездку: быстро отметить средства

/// Лист со всеми средствами на полке: нажатие ставит или снимает «Беру в поездки».
struct TravelPickSheet: View {
    @Query(sort: \Product.name) private var products: [Product]
    @Environment(\.dismiss) private var dismiss

    private var shelf: [Product] { products.filter(\.isOnShelf) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BloomSheetHeader(title: "В поездку") { dismiss() }
                Text("Отмеченные появятся на полке в «В поездку»")
                    .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                VStack(spacing: 0) {
                    ForEach(Array(shelf.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                        Button {
                            withAnimation(.snappy) { p.isTravel.toggle() }
                            UISelectionFeedbackGenerator().selectionChanged()
                        } label: {
                            HStack(spacing: 12) {
                                ProductThumb(product: p, size: CGSize(width: 44, height: 44), radius: 14)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(p.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                        .lineLimit(1)
                                    if !p.brand.isEmpty {
                                        Text(p.brand).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 8)
                                Image(systemName: p.isTravel ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22, weight: .regular))
                                    .foregroundStyle(p.isTravel ? Color.bloomInk : Color.bloomChevron)
                            }
                            .frame(minHeight: 60)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(p.isTravel ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(BloomBackground())
        .presentationCornerRadius(32)
    }
}

/// Тост «Отменить» над нижней панелью.
struct UndoToast: View {
    @ObservedObject var center = UndoCenter.shared
    var body: some View {
        VStack {
            Spacer()
            if let item = center.item {
                HStack(spacing: 12) {
                    Text(item.message).font(.app(size: 15, weight: .medium)).foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    Button { withAnimation(.snappy) { center.performUndo() } } label: {
                        Text("Отменить").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomLime)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .frame(minHeight: 52)
                .background(Color.bloomInk, in: Capsule())
                .shadow(color: Color.bloomInk.opacity(0.25), radius: 12, y: 6)
                .padding(.horizontal, 20)
                .padding(.bottom, 92)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(item.id)
            }
        }
        .animation(.snappy, value: center.item?.id)
    }
}

/// Отдельное прозрачное окно над всеми экранами и листами: тост «Отменить» виден и над карточкой,
/// открытой поверх (из уведомления, поиска), а нажатия мимо тоста проходят насквозь.
@MainActor
enum ToastWindow {
    private static var window: UIWindow?

    static func install() {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = PassThroughWindow(windowScene: scene)
        let host = UIHostingController(rootView: UndoToast())
        host.view.backgroundColor = .clear
        w.rootViewController = host
        w.windowLevel = .alert + 1
        w.isHidden = false
        window = w
    }
}

private final class PassThroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // SwiftUI рисует кнопки без отдельных UIView, поэтому пропускаем нажатия по геометрии:
        // окно забирает только полосу тоста внизу и только пока тост на экране.
        let toastBand = bounds.height - safeAreaInsets.bottom - 92 - 60
        guard MainActor.assumeIsolated({ UndoCenter.shared.item != nil }), point.y >= toastBand,
              point.y <= bounds.height - safeAreaInsets.bottom - 80 else { return nil }
        return super.hitTest(point, with: event)
    }
}

// MARK: - Значки карточки

enum BadgeKind: String, Identifiable {
    case new, gift, review, opened
    var id: String { rawValue }
}

/// Мягкий чип значка: включён — пастельный фон и заливная иконка, выключен — серый фон и контур.
struct BadgeChip: View {
    var title: String
    var icon: String
    var tint: BloomTint
    var isOn: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isOn ? Color(hex: 0x2A2530) : Color.bloomChevron)
                Text(title).font(.app(size: 15, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? Color.bloomInk : Color.bloomMuted)
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(isOn ? tint.soft : Color.bloomCanvas, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "да" : "нет")
    }
}

/// Короткое пояснение к значку и одно действие: поставить или снять.
struct BadgeInfoSheet: View {
    let kind: BadgeKind
    @Bindable var product: Product
    @Environment(\.dismiss) private var dismiss

    private var isOn: Bool {
        switch kind {
        case .new: true
        case .gift: product.isBrandGift
        case .review: product.needsReview
        case .opened: product.isOpened
        }
    }

    private var title: String {
        switch kind {
        case .new: "Новое"
        case .gift: "Подарок от бренда"
        case .review: "Сделать обзор"
        case .opened: product.isOpened ? "Открыто" : "Не вскрыто"
        }
    }

    private var icon: (String, BloomTint) {
        switch kind {
        case .new: ("star.fill", .mint)
        case .gift: ("gift.fill", .violet)
        case .review: ("video.fill", .blue)
        case .opened: (product.isOpened ? "seal.fill" : "seal", .peach)
        }
    }

    private var message: String {
        switch kind {
        case .new: "Появляется само, когда средство добавлено, и исчезает через 7 дней."
        case .gift: "PR-рассылка или подарок от бренда. Тот же признак, что «Подарок» в блоке «Откуда»."
        case .review: "Напоминание себе: снять обзор или написать отзыв об этом средстве."
        case .opened:
            if let date = product.openingDate { "Вскрыто \(BloomFormat.dayMonth(date)). Срок после вскрытия считается от этой даты." }
            else { "Средство ещё не открывали. Отметьте, когда вскроете — начнётся отсчёт срока после вскрытия." }
        }
    }

    private var actionTitle: String? {
        switch kind {
        case .new: nil
        case .gift, .review: isOn ? "Снять значок" : "Поставить значок"
        case .opened: isOn ? "Убрать дату вскрытия" : "Вскрыто сегодня"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SoftIcon(systemName: icon.0, tint: icon.1, size: 44)
                Text(title).font(.display(size: 24)).foregroundStyle(Color.bloomInk)
            }
            .padding(.top, 24)
            Text(message).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let actionTitle {
                Button(actionTitle) { perform() }
                    .buttonStyle(BloomPrimaryButtonStyle())
            }
            Button { dismiss() } label: {
                Text(actionTitle == nil ? "Понятно" : "Закрыть").font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomMuted)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(BloomBackground())
        .presentationDetents([.height(actionTitle == nil ? 240 : 300)])
        .presentationCornerRadius(32)
    }

    private func perform() {
        switch kind {
        case .new: break
        case .gift:
            product.isBrandGift.toggle()
            product.source = product.isBrandGift ? .brandPR : .bought
        case .review: product.needsReview.toggle()
        case .opened: product.setOpened(!product.isOpened)
        }
        Haptics.soft()
        dismiss()
    }
}
