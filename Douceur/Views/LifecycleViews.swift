import SwiftUI
import SwiftData

// Экраны и детали жизненного цикла: «Сколько осталось», «Купила снова», «Обновить», лимит бесплатной версии.

// MARK: - Сколько осталось

/// Ползунок 0–100 % с шагом 5: заливка аквой, белая ручка.
struct RemainingSlider: View {
    @Binding var value: Int
    var onRelease: (Int) -> Void = { _ in }

    static let gradient = LinearGradient(colors: [Color(hex: 0x85D0D1), Color(hex: 0x62C8CB), Color(hex: 0x2FA9AD)],
                                         startPoint: .leading, endPoint: .trailing)

    private let knob: CGFloat = 28
    /// Направление жеста решается на первых 10 pt: вертикальный свайп оставляем прокрутке (NEW-03).
    @State private var horizontalDrag: Bool?
    @State private var dragStart = 0

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let travel = max(width - knob, 1)
            let x = travel * CGFloat(value) / 100
            ZStack(alignment: .leading) {
                Capsule().fill(Color.bloomInk.opacity(0.07)).frame(height: 12)
                Capsule().fill(Self.gradient)
                    .frame(width: max(x + knob / 2, 12), height: 12)
                    .shadow(color: Color(hex: 0x2FA9AD).opacity(0.3), radius: 6, y: 2)
                Circle().fill(Color.bloomKnob)
                    .frame(width: knob, height: knob)
                    .shadow(color: Color.bloomShadow.opacity(0.18), radius: 5, y: 2)
                    .overlay(Circle().stroke(Color.bloomKnob, lineWidth: 1))
                    // S1: тянуть можно только за бегунок (зона касания 48 pt вокруг него).
                    // Свайп по остальной полосе и по заголовку достаётся перелистыванию разделов.
                    .frame(width: 48, height: 44)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 4, coordinateSpace: .named("remaining-track"))
                            .onChanged { g in
                                if horizontalDrag == nil {
                                    horizontalDrag = abs(g.translation.width) >= abs(g.translation.height)
                                    dragStart = value
                                }
                                guard horizontalDrag == true else { return }
                                let startX = travel * CGFloat(dragStart) / 100 + knob / 2
                                set(x: startX + g.translation.width, travel: travel)
                            }
                            .onEnded { _ in
                                if horizontalDrag == true { onRelease(value) }
                                horizontalDrag = nil
                            }
                    )
                    .offset(x: x - (48 - knob) / 2)
            }
            .frame(height: 44)
            .coordinateSpace(.named("remaining-track"))
            .contentShape(Rectangle())
            // Касание ставит значение только на самой полосе (±14 pt по высоте), не на всей строке.
            .onTapGesture(coordinateSpace: .local) { location in
                guard abs(location.y - 22) <= 14 else { return }
                set(x: location.x, travel: travel)
                onRelease(value)
            }
        }
        .frame(height: 44)
        .accessibilityElement()
        .accessibilityLabel(L("Сколько осталось"))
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

    private func set(x: CGFloat, travel: CGFloat) {
        let raw = Double((x - knob / 2) / travel) * 100
        let stepped = min(max(Int((raw / 5).rounded()) * 5, 0), 100)
        if stepped != value {
            value = stepped
            // Отметки только на 0, 25, 50, 75 и 100 % — не на каждом шаге.
            if stepped % 25 == 0 { Haptics.selection() }
        }
    }
}

/// Строка «сколько осталось» под фото на плитке: тонкая полоса ауры и «45%».
struct RemainingLine: View {
    var percent: Int
    var body: some View {
        HStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.bloomInk.opacity(0.08))
                    Capsule().fill(RemainingSlider.gradient)
                        .frame(width: max(geo.size.width * CGFloat(percent) / 100, 4))
                }
            }
            .frame(height: 5)
            Text(AppLocale.percent(percent)).font(.app(size: 12, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .monospacedDigit()
        }
        .accessibilityElement()
        .accessibilityLabel(L("Осталось \(percent) процентов"))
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
            Text(AppLocale.percent(percent)).font(.app(size: 12, weight: .semibold)).foregroundStyle(Color.bloomInk)
        }
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(Color.white.opacity(0.92), in: Capsule())
        .accessibilityElement()
        .accessibilityLabel(L("Осталось \(percent) процентов"))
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
    /// Цена новой упаковки: по умолчанию — прежняя цена и валюта (r16).
    @State private var priceText = ""
    @State private var currency = ""
    @FocusState private var priceFocused: Bool
    @Query private var customCategories: [CustomCategory]

    /// Для листа лимита — своя подкатегория, если она есть (NEW-17).
    private var limitTitle: String {
        customCategories.first { $0.id == product.customCategoryID }?.title
            ?? (product.hasCategory ? product.category.title : L("Без типа"))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            BloomSheetHeader(title: L("Купить снова"), doneTitle: L("На полку"), onCancel: { dismiss() }) { confirm() }

            HStack(spacing: 12) {
                ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(product.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .lineLimit(1)
                    Text(L("\(product.packCount + 1)-я упаковка")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                }
                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                HStack {
                    Text(L("Дата покупки")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer()
                    BloomCompactDatePicker(title: L("Дата покупки"), selection: $purchaseDate, upTo: .now)
                }
                .frame(minHeight: 54)
                Rectangle().fill(Color.bloomLine).frame(height: 1)
                HStack {
                    Text(L("Годен до")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer()
                    if let expiryBinding {
                        BloomCompactDatePicker(title: L("Годен до"), selection: expiryBinding)
                        Button { withAnimation(.snappy) { expiry = nil } } label: {
                            Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Color.bloomMuted)
                                .frame(width: 32, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("Убрать срок"))
                    } else {
                        // Срок ставит только выбор в календаре: сами дату не придумываем (R16-3).
                        BloomCompactDatePicker(title: L("Годен до"),
                                               selection: Binding(get: { Calendar.current.date(byAdding: .year, value: 1, to: purchaseDate) ?? purchaseDate },
                                                                  set: { expiry = $0 }),
                                               emptyTitle: L("Указать"), requiresPick: true)
                    }
                }
                .frame(minHeight: 54)
                // QA run 10, B4: новую упаковку купила сама — цена есть и у бывшего подарка.
                do {
                    Rectangle().fill(Color.bloomLine).frame(height: 1)
                    HStack(spacing: 10) {
                        Text(L("Цена")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        TextField("", text: $priceText, prompt: priceFocused ? nil : Text(L("не обязательно")).foregroundStyle(Color.bloomMuted))
                            .keyboardType(.decimalPad)
                            .font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                            .multilineTextAlignment(.trailing)
                            .focused($priceFocused)
                            .accessibilityLabel(L("Цена новой упаковки"))
                        Menu {
                            Picker(L("Валюта"), selection: $currency) {
                                ForEach(Lifecycle.currencyOptions(including: currency), id: \.code) { Text($0.title).tag($0.code) }
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Text(Lifecycle.symbol(for: currency)).font(.app(size: 15, weight: .semibold))
                                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).accessibilityHidden(true)
                            }
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(Color.bloomCanvas, in: Capsule())
                        }
                        .accessibilityLabel(L("Валюта: \(Lifecycle.symbol(for: currency))"))
                    }
                    .frame(minHeight: 54)
                }
            }
            .padding(.horizontal, 16)
            .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

            Text(product.isBrandGift
                 ? L("Оценки, оттенок, фото и любимое останутся. Вскрытие обнулится, отметка «Подарок» снимется.")
                 : L("Оценки, оттенок, фото и любимое останутся. Вскрытие обнулится."))
                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                .padding(.horizontal, 4)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        // Касание мимо поля закрывает клавиатуру: у поля и кнопок свои жесты, они важнее.
        .contentShape(Rectangle())
        .onTapGesture { priceFocused = false }
        .background(BloomBackground())
        .presentationDetents([.height(520)])
        // У цифровой клавиатуры цены нет клавиши ввода — «Готово» над ней. Своя полоса, а не `.toolbar(.keyboard)`:
        // тот не появлялся, когда лист открыт с главной без NavigationStack (QA run 10, B5).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if priceFocused {
                HStack {
                    Spacer()
                    Button { priceFocused = false } label: {
                        Text(L("Готово")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 16).frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .background(Color.bloomCard)
            }
        }
        .presentationCornerRadius(32)
        .onAppear {
            priceText = product.price.map { $0.formatted(.number.grouping(.never).precision(.fractionLength(0...2))) } ?? ""
            currency = product.currencyCode.isEmpty ? Lifecycle.defaultCurrency : product.currencyCode
        }
        .sheet(isPresented: $showsLimit) {
            ProLimitSheet(typeTitle: limitTitle)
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
        withAnimation(.snappy) {
            product.buyAgainWithUndo(purchaseDate: purchaseDate, expiry: expiry,
                                     price: ProductDetailView.number(priceText), currency: currency)
        }
        ExpiryReminders.shared.scheduleSoon(context: modelContext)
        if product.effectiveExpiry != nil, product.reminderEnabled { ReminderPermissionPrompt.shared.offerIfNeeded() }
        Haptics.success()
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
    @State private var showsLimit = false

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(destination: ProductDetailView(product: product)) {
                HStack(spacing: 12) {
                    ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 14)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(product.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        // Подзаголовок не обрезаем: при длинном названии он просто переносится (NEW-10).
                        Text(subtitle).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: onBuyAgain) {
                Text(L("Купить снова"))
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomOnAction)
                    .lineLimit(1).fixedSize()
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 34)
                    .background(Color.bloomAction, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Купить снова: \(product.displayName)"))
        }
        .padding(.vertical, 10)
        .frame(minHeight: 64)
        .contextMenu {
            if product.canReturnToShelf {
                Button(L("Вернуть на полку"), systemImage: "arrow.uturn.backward") {
                    let target = product, context = modelContext
                    // Меню закрывается с анимацией, действие после неё.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        if Lifecycle.canAdd(key: target.limitKey, context: context, excluding: target) {
                            withAnimation(.snappy) { target.returnToShelfWithUndo() }
                        } else {
                            showsLimit = true
                        }
                    }
                }
            }
            Button(L("Выбросить"), systemImage: "trash") {
                withAnimation(.snappy) { product.discardWithUndo() }
                try? modelContext.save()
            }
        }
        .sheet(isPresented: $showsLimit) { ProLimitSheet(typeTitle: product.typeTitle) }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let finished = product.finishedAt { parts.append("\(product.isBrush ? L("отложено") : L("закончилось")) \(BloomFormat.dayMonthShort(finished))") }
        if let left = product.daysUntilAutoArchive {
            parts.append(left == 0 ? L("в архив сегодня") : L("в архив через \(left)\u{00A0}дн"))
        }
        return parts.isEmpty ? (product.isBrush ? L("Пора обновить") : L("Закончилось")) : parts.joined(separator: " · ").capitalizedFirst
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
                    HStack { ShelfBackButton(); Spacer(); ProfileHeaderButton() }.padding(.top, 4)
                    BloomTitle(title: L("Пора обновить"), subtitle: subtitle).padding(.top, 14)
                    if refill.isEmpty {
                        QuietEmptyState(title: L("Всё на месте"), message: L("Сюда попадает то, что закончилось"))
                            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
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
        guard let days = Lifecycle.refillDays else { return L("Купить снова?") }
        switch days {
        case 14: return L("Купить снова? Через 2 недели уйдёт в архив")
        case 30: return L("Купить снова? Через месяц уйдёт в архив")
        case 90: return L("Купить снова? Через 3 месяца уйдёт в архив")
        default: return L("Купить снова? Через \(days) \(BloomFormat.days(days)) уйдёт в архив")
        }
    }
}

/// Блок главной «Пора обновить · N» — только когда есть что обновить. Компактный: до двух строк.
struct RefillHomeBlock: View {
    let products: [Product]
    @State private var buyAgain: Product?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("Пора обновить · \(products.count)"))
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if products.count > 2 {
                    NavigationLink(destination: RefillListView()) {
                        Text(L("Все")).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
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
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
        .sheet(item: $buyAgain) { BuyAgainSheet(product: $0) }
    }
}

// MARK: - Лимит бесплатной версии

/// Мягкий лист «В этом типе уже 5 средств»: что даёт Pro, чёрная кнопка и «Не сейчас». Ничего не блокирует.
struct ProLimitSheet: View {
    static var customCategories: ProLimitSheet {
        ProLimitSheet(typeTitle: "", limit: 0,
                      headline: L("Свои категории в Pro"),
                      message: L("Добавляйте на полку собственные категории рядом со встроенными. Всё, что уже есть, остаётся с вами."))
    }

    var typeTitle: String
    /// Для других лимитов (своя подкатегория): своё число, заголовок и пояснение.
    var limit: Int = Lifecycle.freeLimit
    var headline: String?
    var message: String?
    @Environment(\.dismiss) private var dismiss
    @State private var showsPro = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShaderTile(shader: .lilac, radius: 30, padding: 22, neon: true) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .bottom, spacing: 10) {
                        if limit > 0 {
                            DotNumber(text: "\(limit)", size: 56)
                            Text(L("из \(limit)")).font(.app(size: 17, weight: .semibold)).padding(.bottom, -3)
                        }
                        Spacer()
                        TravelOrb(size: 64)
                    }
                    Text(headline ?? L("В «\(typeTitle)» уже \(Lifecycle.freeLimit) средств"))
                        .font(.display(size: 24))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(message ?? L("Бесплатно в одном типе до \(Lifecycle.freeLimit) средств. Место освободится, когда отметите средство «Закончилось». С Pro полка без ограничений."))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 24)

            VStack(alignment: .leading, spacing: 10) {
                point(L("Без ограничений на полке"))
                point(L("Напоминания о сроках"))
                point(L("История упаковок и срок «Пора обновить»"))
                point(L("Свои разделы, категории и значки"))
            }
            .padding(.top, 20)
            .padding(.horizontal, 4)

            Spacer(minLength: 16)

            Button(L("Подробнее о Pro")) { showsPro = true }
                .buttonStyle(BloomPrimaryButtonStyle())
            Button { dismiss() } label: {
                Text(L("Не сейчас")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomMuted)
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
        // Pro оформили прямо отсюда: лист с лимитом больше не нужен.
        .onChange(of: ProAccess.isPro) { _, pro in if pro { dismiss() } }
    }

    private func point(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark").accessibilityHidden(true)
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
            option(L("Куплено"), selected: !isGift) { isGift = false }
            option(L("Подарок"), selected: isGift) { isGift = true }
        }
        .accessibilityElement(children: .contain)
        .padding(3)
        .bloomSurface(Capsule())
    }

    private func option(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Text(title)
                .font(.app(size: 13, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? MarkPalette.aqua.ink : Color.bloomMuted)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(selected ? MarkPalette.aqua.soft : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}


/// Плашка «Отменить» над нижней панелью (вместо «Вы уверены?»): белая, мягкая тень, текст и чёрная ссылка
/// на лаймовой подложке. Держится 5 секунд.
struct UndoToast: View {
    @ObservedObject var center = UndoCenter.shared
    var body: some View {
        VStack {
            if !center.prefersTop { Spacer() }
            if let item = center.item {
                HStack(spacing: 12) {
                    Image(systemName: item.isInfo ? "checkmark.circle.fill" : "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 20))
                        // QA run 9, B8: в тёмной теме — светлая стрелка на тёмно-лавандовом кружке.
                        .foregroundStyle(Color(light: 0x93E2BF, dark: 0xF4F0FA),
                                         Color(light: 0x16151C, dark: 0x3A2F5C))
                        .accessibilityHidden(true)
                    Text(item.message).font(.app(size: 15, weight: .medium)).foregroundStyle(Color.bloomInk)
                        .lineLimit(2).minimumScaleFactor(0.9)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                    Spacer(minLength: 8)
                    if !item.isInfo {
                    Button { withAnimation(.snappy) { center.performUndo() } } label: {
                        // QA X10: «Отменить» не сжимается — сокращается сообщение.
                        Text(L("Отменить")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomAccentText)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 14)
                            .frame(height: 34)
                            .background(Color.bloomAccent, in: Capsule())
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, item.isInfo ? 16 : 8)
                .frame(minHeight: 56)
                .background(Color(light: 0xFFFFFF, dark: 0x2E2742), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                // Край плашки виден и на тёмной карточке под ней.
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color(light: Color.clear, dark: Color(hex: 0xB9A6FF).opacity(0.35)), lineWidth: 0.8))
                .shadow(color: Color.bloomShadow.opacity(0.14), radius: 18, y: 8)
                .padding(.horizontal, 20)
                // В карточке — сверху, под шапкой, чтобы не закрывать кнопки внизу (QA run-6).
                .padding(.top, center.prefersTop ? center.topInset : 0)
                .padding(.bottom, center.prefersTop ? 0 : 92)
                .transition(.move(edge: center.prefersTop ? .top : .bottom).combined(with: .opacity))
                .id(item.id)
                .accessibilityElement(children: .contain)
            }
            if center.prefersTop { Spacer() }
        }
        .animation(.snappy, value: center.item?.id)
        .sensoryFeedback(.warning, trigger: center.item?.id) { _, new in new != nil && center.item?.isInfo != true }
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
        w.overrideUserInterfaceStyle = AppAppearance.current.interfaceStyle
        w.isHidden = false
        window = w
    }
}

private final class PassThroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // SwiftUI рисует кнопки без отдельных UIView, поэтому пропускаем нажатия по геометрии:
        // окно забирает только полосу тоста и только пока тост на экране.
        // Тост бывает в 2 строки (до ~84 pt). В карточке он сверху, под шапкой (UndoToast, отступ 62).
        let (shown, top, inset) = MainActor.assumeIsolated {
            // Сообщение без «Отменить» нажатий не забирает.
            (UndoCenter.shared.item.map { !$0.isInfo } ?? false, UndoCenter.shared.prefersTop, UndoCenter.shared.topInset)
        }
        guard shown else { return nil }
        let band: ClosedRange<CGFloat> = top
            ? (safeAreaInsets.top + inset - 4)...(safeAreaInsets.top + inset + 88)
            : (bounds.height - safeAreaInsets.bottom - 92 - 88)...(bounds.height - safeAreaInsets.bottom - 80)
        guard band.contains(point.y) else { return nil }
        return super.hitTest(point, with: event)
    }
}

// MARK: - Значки карточки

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
                    .accessibilityHidden(true)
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
        .accessibilityValue(isOn ? L("да") : L("нет"))
    }
}

// MARK: - Своя категория

/// «+ Своя категория»: живёт на уровне типов зоны (рядом с «Хайлайтер», «Тон», «Румяна»).
/// Функция Pro: без него открывается лист о Pro (решение 28.12).
struct NewSubcategoryFlow: ViewModifier {
    @Binding var isPresented: Bool
    var sectionKey: String
    var onCreated: (CustomCategory) -> Void = { _ in }
    @State private var showsAlert = false
    @State private var showsLimit = false
    @State private var title = ""

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, open in
                guard open else { return }
                isPresented = false
                if ProAccess.isPro {
                    title = ""
                    showsAlert = true
                } else {
                    showsLimit = true
                }
            }
            // r14: вместо системного алерта — лист с названием и выбором значка.
            .sheet(isPresented: $showsAlert) {
                SubcategoryEditorSheet(mode: .create(sectionKey: sectionKey, insideZone: true),
                                       prefillTitle: DebugArgs.value("-category-title") ?? "", onSaved: onCreated)
            }
            .sheet(isPresented: $showsLimit) {
                ProLimitSheet.customCategories
            }
    }
}

extension View {
    func newSubcategoryFlow(isPresented: Binding<Bool>, sectionKey: String,
                            onCreated: @escaping (CustomCategory) -> Void = { _ in }) -> some View {
        modifier(NewSubcategoryFlow(isPresented: isPresented, sectionKey: sectionKey, onCreated: onCreated))
    }
}

/// Плашка «+ Своя подкатегория» в ряду типов зоны.
struct NewSubcategoryChip: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "plus").accessibilityHidden(true).font(.system(size: 12, weight: .bold))
                Text(L("Своя категория")).font(.app(size: 13, weight: .semibold))
            }
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .overlay(Capsule().stroke(Color.bloomLine, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            .frame(minHeight: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Добавить свою категорию"))
    }
}


/// Касание мимо поля закрывает клавиатуру во всём приложении (QA run 8, B3): у цифровой
/// клавиатуры нет клавиши ввода. Распознаватель на окне не отменяет касаний — кнопки работают как прежде,
/// а касание по самому полю ввода клавиатуру не трогает.
@MainActor
enum TapToDismissKeyboard {
    private static var installed = Set<ObjectIdentifier>()
    private static let delegate = Delegate()

    private static var selectObserver: NSObjectProtocol?

    static func install() {
        // Приёмка 20, R11-1: в цифровом поле (цена, объём) при фокусе выделяем всё —
        // ввод заменяет прежнее значение, а не дописывается перед ним (было 1590 → «16901590»).
        if selectObserver == nil {
            selectObserver = NotificationCenter.default.addObserver(
                forName: UITextField.textDidBeginEditingNotification, object: nil, queue: .main
            ) { note in
                guard let field = note.object as? UITextField,
                      [.decimalPad, .numberPad].contains(field.keyboardType),
                      field.text?.isEmpty == false else { return }
                DispatchQueue.main.async { field.selectAll(nil) }
            }
        }
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows where !installed.contains(ObjectIdentifier(window)) {
                let tap = UITapGestureRecognizer(target: delegate, action: #selector(Delegate.tapped(_:)))
                tap.cancelsTouchesInView = false
                tap.delegate = delegate
                window.addGestureRecognizer(tap)
                installed.insert(ObjectIdentifier(window))
            }
        }
    }

    final class Delegate: NSObject, UIGestureRecognizerDelegate {
        @objc func tapped(_ g: UITapGestureRecognizer) { g.view?.endEditing(true) }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var v = touch.view
            while let current = v {
                if current is UITextField || current is UITextView { return false }
                v = current.superview
            }
            return true
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}
