import SwiftUI
import SwiftData
import PhotosUI

/// Карточка средства (макет 04-Card2).
struct ProductDetailView: View {
    @Query private var customCategories: [CustomCategory]
    @Query private var customBadges: [CustomBadge]
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var shareImage: Image?
    @State private var showsShadePicker = false
    @State private var scrollToMetrics = 0
    @State private var showsReminders = false
    @State private var showsPro = false
    @State private var showsDeleteConfirm = false
    @State private var scrollToDates = 0
    @State private var editingDate: DateField?
    @State private var showsBuyAgain = false
    @State private var showsFinishedPrompt = false
    @State private var showsLimit = false
    @State private var showsSpareConfirmation = false
    @State private var showsPacks = false
    /// `-card-edit` и `-card-photo-menu` — только для снимков: сразу «Изменить» или лист фото.
    @State private var showsEdit = ProcessInfo.processInfo.arguments.contains("-card-edit")
    @Environment(\.colorScheme) private var scheme
    /// «В подборку» из карточки.
    @State private var showsCollections = false
    @Query(sort: \ProductCollection.createdAt) private var r24Collections: [ProductCollection]
    @State private var section: CardSection = .main
    @State private var sectionDirection = 1
    @State private var swipeOffset: CGFloat = 0
    @State private var resetTarget: ProductState?
    @State private var asksDiscard = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var priceText = ""
    @State private var volumeText = ""
    @FocusState private var focusedField: Field?
    @Environment(\.dynamicTypeSize) private var typeSize
    // r15: закреплённая шапка и крупное фото.
    @State private var scrollY: CGFloat = 0
    @State private var scrollBaseline: CGFloat?
    @State private var heroHeight: CGFloat = 420
    /// Раздел сменили на прокрученной карточке: короткому разделу оставляем высоту экрана,
    /// иначе прокрутка упирается в конец и страницу отбрасывает к фото (R14-7).
    @State private var keepsSectionHeight = false
    private let debugPull = CGFloat(Double(DebugArgs.value("-card-pull") ?? "") ?? 0)
    /// Двойной тап по фото — «Любимое» и короткая вспышка сердца.
    @State private var heartBurst = ProcessInfo.processInfo.arguments.contains("-card-heart-burst")
    @State private var showsPhotoOptions = ProcessInfo.processInfo.arguments.contains("-card-photo-menu")
    /// `-card-open-badges` — только для снимков: сразу лист «Значки».
    @State private var showsBadgesSheet = ProcessInfo.processInfo.arguments.contains("-card-open-badges")

    private enum Field { case location, note, volume, price, shop }
    /// r32: блок «Дополнить карточку» — лист «Годен до» и переход к полю в разделе «Покупка».
    @State private var showsExpirySheet = false
    @State private var scrollToPurchase = 0
    @State private var pendingFocus: Field?
    @State private var showsOpenConfirm = false
    private enum DateField: Hashable { case purchase, opening, expiry }

    /// Всё, от чего зависит напоминание: при изменении перепланируем.
    private var reminderSignature: String {
        [product.expiryDate?.description ?? "-", product.openingDate?.description ?? "-", "\(product.paoMonths)",
         product.state.rawValue, "\(product.isBrush)", "\(product.reminderEnabled)", "\(product.reminderLeadDays)", "\(product.reminderHour)"]
            .joined(separator: "|")
    }

    /// Всё, что правится прямо в карточке: при изменении сохраняем сразу (NEW-09),
    /// а не ждём автосохранения SwiftData — иначе правка теряется при жёстком закрытии.
    private var saveSignature: String {
        [product.name, product.brand, product.reviewText, product.storageLocation, product.shop, product.shade,
         "\(product.rating)", "\(product.remainingPercent)", "\(product.price ?? -1)", "\(product.volumeValue ?? -1)",
         product.volumeUnit, "\(product.isFavorite)", "\(product.isBrandGift)", "\(product.needsReview)",
         "\(product.quantity)", "\(product.hidesCompletionHints)", product.customBadgeIDs.joined(separator: ","),
         product.lastUsedAt?.description ?? "-", product.purchaseDate?.description ?? "-", reminderSignature]
            .joined(separator: "|")
    }

    var body: some View {
        mainBody
            .alert(L("Ещё одна такая уже на полке"), isPresented: $showsSpareConfirmation) {
                Button(L("Готово")) {}
            } message: {
                Text(L("Закрытая карточка с тем же названием, оттенком и оценками. Даты и цену можно внести отдельно."))
            }
            // Удаление с подтверждением (решение 02.01); плашка «Отменить» после него остаётся.
            .alert(L("Удалить средство?"), isPresented: $showsDeleteConfirm) {
                Button(L("Удалить"), role: .destructive) {
                    let context = modelContext
                    let target = product
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { Lifecycle.deleteWithUndo(target, context: context) }
                }
                Button(L("Отмена"), role: .cancel) {}
            } message: {
                Text(L("Карточка, фото и оценки пропадут с полки."))
            }
            .alert(L("Закончилось?"), isPresented: $showsFinishedPrompt) {
                Button(L("Да, закончилось")) { finish() }
                Button(L("Ещё есть"), role: .cancel) { product.remainingPercent = 5 }
            } message: {
                Text(L("Перенесём в «Пора обновить», купить снова можно одним нажатием."))
            }
            .sheet(isPresented: $showsBuyAgain) { BuyAgainSheet(product: product) }
            .sheet(isPresented: $showsEdit) { EditProductSheet(product: product) }
            .sheet(isPresented: $showsCollections) {
                R24AddToCollectionSheet(productUIDs: [product.uid]).presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showsBadgesSheet) { BadgesSheet(product: product) }
            .sheet(isPresented: $showsLimit) { ProLimitSheet(typeTitle: categoryTitle) }
    }

    /// Дизайн r9: верх карточки (фото, название, статус) — общий, ниже — разделы с переключателем
    /// «Главное · Сроки · Оценка · Покупка». Переключатель прилипает к верху при прокрутке,
    /// разделы листаются свайпом вбок.
    /// r32: раскладка «В», как у подборки: фото во всю ширину до верха экрана уходит под лист цвета фона.
    private var mainBody: some View {
        GeometryReader { geo in
        let topInset = geo.safeAreaInsets.top
        let screenH = geo.size.height + topInset + geo.safeAreaInsets.bottom
        // Место, с которого начинается лист (от верха экрана), и видимая часть фото под панелью навигации.
        let sheetTop = min(screenH * 0.42, geo.size.width * 0.95)
        let photoH = max(sheetTop - topInset, 120)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                // `-card-pull N` — только для снимков: симулятор не умеет оттягивать.
                heroTouchArea(height: photoH + debugPull)
                    .id("top")
                LazyVStack(spacing: 16, pinnedViews: [.sectionHeaders]) {
                    titleBlock.id("titleMark")
                    // Закончившееся средство возвращается на полку через «Купила снова» или «Вернуть на полку» (20.12).
                    // r14 (вариант B): белый блок «Статус и значки» сразу под названием.
                    // r16 (вариант а): значки — кружками на фото; под фото дорожка статуса и кнопка «Значки».
                    if product.isOnShelf {
                        // Крупный шрифт: кнопка «Значки» уходит под дорожку, чтобы «Закончилось» не обрезалось (QA W4).
                        let stack = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8))
                            : AnyLayout(HStackLayout(spacing: 8))
                        stack {
                            PhaseTrack(selection: shelfPhase, compact: true, brush: product.isBrush)
                                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                            BadgesButton(count: product.activeMarks.count + product.customBadgeIDs.count) {
                                showsBadgesSheet = true
                            }
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                        }
                    } else { lifecycleCard }
                    Section {
                        // 120 pt: переключатель с полями (60), отступы вокруг раздела (33) и низ листа (32), запас 5.
                        sectionPages
                            .frame(minHeight: keepsSectionHeight ? max(geo.size.height - 120, 0) : 0, alignment: .top)
                    } header: {
                        CardSectionBar(sections: sections, selection: sectionBinding)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(Color.bloomCanvas.padding(.horizontal, -24))
                            .id("sections")
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, minHeight: max(geo.size.height - photoH, 0), alignment: .top)
                // r37, вариант В: у края листа тонкая линия и мягкая тень, чтобы белое фото не сливалось с листом.
                .background {
                    let edge = UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)
                    edge.fill(Color.bloomCanvas)
                        .shadow(color: Color.bloomShadow.opacity(0.10), radius: 14, y: -6)
                        .overlay(alignment: .top) {
                            edge.stroke(Color.bloomCardLine, lineWidth: 1)
                                .mask(alignment: .top) { Rectangle().frame(height: 40) }
                        }
                }
                }
                // Фото — под содержимым: начинается от верха экрана и на 34 pt заходит под скруглённый лист.
                .background(alignment: .top) {
                    heroCover(width: geo.size.width, height: topInset + photoH + debugPull + 34, topInset: topInset)
                }
                .background {
                    GeometryReader { g in
                        Color.clear.preference(key: CardScrollOffsetKey.self, value: g.frame(in: .named("cardScroll")).minY)
                    }
                }
            }
            .coordinateSpace(name: "cardScroll")
            .modifier(CardNoTopScrollEdgeEffect())
            .modifier(CardScrollTracker(scrollY: $scrollY, baseline: $scrollBaseline))
            // Лист доехал до панели навигации: под кнопками и часами — ровный фон экрана.
            .overlay(alignment: .top) {
                Color.bloomCanvas
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.bloomLine).frame(height: 0.5) }
                    .frame(height: topInset)
                    .offset(y: -topInset)
                    .opacity(headerMaterialProgress)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // Вернулись к самому верху: запас по высоте больше не нужен, под коротким разделом не остаётся пустоты.
            .onChange(of: scrollY <= 0.5) { _, atTop in
                if atTop { keepsSectionHeight = false }
            }
            .onAppear { heroHeight = photoH }
            .onChange(of: photoH) { _, h in heroHeight = h }
            .onChange(of: scrollToMetrics) { _, _ in
                go(to: .rating)
                withAnimation(.snappy) { proxy.scrollTo("sections", anchor: .top) }
            }
            .onChange(of: scrollToPurchase) { _, _ in
                go(to: .purchase)
                withAnimation(.snappy) { proxy.scrollTo("sections", anchor: .top) }
                // Клавиатура — после перелистывания раздела: поле к этому времени уже построено.
                let field = pendingFocus
                pendingFocus = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { focusedField = field }
            }
            .onChange(of: scrollToDates) { _, _ in
                go(to: ProcessInfo.processInfo.arguments.contains("-card-scroll-purchase") ? .purchase : .dates)
                withAnimation(.snappy) { proxy.scrollTo("sections", anchor: .top) }
            }
            .onAppear {
                // `-card-section 0…3` и `-card-section-scroll` — только для снимков.
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-card-section"), i + 1 < args.count, let n = Int(args[i + 1]),
                   let s = CardSection(rawValue: n) { section = s }
                if let i = args.firstIndex(of: "-card-swipe-offset"), i + 1 < args.count, let dx = Double(args[i + 1]) {
                    swipeOffset = dx
                }
                if args.contains("-card-section-scroll") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { proxy.scrollTo("sections", anchor: .top) }
                }
                // Только для снимков: `-card-scroll-pos mid|title|sections|bottom`.
                if let pos = DebugArgs.value("-card-scroll-pos") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        switch pos {
                        case "mid": proxy.scrollTo("titleMark", anchor: UnitPoint(x: 0.5, y: 0.42))
                        case "title": proxy.scrollTo("titleMark", anchor: .top)
                        case "bottom": proxy.scrollTo("bottom", anchor: .bottom)
                        default: proxy.scrollTo("sections", anchor: .top)
                        }
                    }
                }
            }
        }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(cardBackground)
        .modifier(ResetOpeningQuestion(target: $resetTarget, product: product) { state in
            if !product.isOnShelf { product.finishedAt = nil }
            withAnimation(.snappy) { product.changeStateWithUndo(to: state) }
        })
        .modifier(DiscardQuestion(isPresented: $asksDiscard, product: product) {
            withAnimation(.snappy) { product.discardWithUndo() }
            try? modelContext.save()
        })
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Пока печатают, большая кнопка не нужна: она закрывала поле и «Готово» над клавиатурой.
            if focusedField != nil {
                // Системная панель над клавиатурой в карточке не появляется — своя «Готово» справа.
                HStack {
                    Spacer()
                    Button { focusedField = nil } label: {
                        Text(L("Готово")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 18)
                            .frame(height: 40)
                            .background(.regularMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.7), lineWidth: 0.6))
                            .shadow(color: Color.bloomShadow.opacity(0.12), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            } else if product.isOnShelf { usedTodayButton }
        }
        // Панель навигации прозрачная, но остаётся на месте (как у подборки): по её цветовой схеме система
        // красит время и значки строки состояния, светлые на тёмном фото и тёмные на светлом.
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { barButtons }
        .toolbarBackground(Color.clear, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(sheetUnderBar ? nil : heroScheme, for: .navigationBar)
        .hidesBloomTabBar()
        .sheet(isPresented: $showsExpirySheet) {
            DateSheet(title: L("Годен до"),
                      // Срока ещё нет: в колесе стоит дата через год, а не сегодня, чтобы «Готово» не делало средство срочным (R14-1).
                      selection: Binding(get: { product.expiryDate ?? Calendar.current.date(byAdding: .year, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? .now },
                                         set: { product.expiryDate = $0 }),
                      range: nil, upTo: nil, requiresPick: product.expiryDate == nil)
        }
        // Плашка «Отменить» на карточке — сверху: внизу кнопки «Купила снова / Выбросила» и «Использовала сегодня».
        .onAppear { UndoCenter.shared.topPlacementScreens += 1 }
        .onDisappear { UndoCenter.shared.topPlacementScreens = max(UndoCenter.shared.topPlacementScreens - 1, 0) }
        // Цену могли поменять не в поле (лист «Купила снова»): поле показывает то, что в средстве (QA W2).
        // Модификатор на всём экране: страница «Покупка» в этот момент может быть не построена.
        .onChange(of: product.price) { _, price in
            guard Self.number(priceText) != price else { return }
            priceText = Self.priceString(price)
        }
        .onAppear {
            renderShareImage()
            priceText = Self.priceString(product.price)
            volumeText = product.volumeValue.map { $0.formatted(.number.grouping(.never).precision(.fractionLength(0...1))) } ?? ""
            if ProcessInfo.processInfo.arguments.contains("-open-buy-again"), !product.isOnShelf { showsBuyAgain = true }
            if ProcessInfo.processInfo.arguments.contains("-card-open-packs") { showsPacks = true }
            if ProcessInfo.processInfo.arguments.contains("-card-focus-price") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { focusedField = .price }
            }
            if ProcessInfo.processInfo.arguments.contains("-card-scroll-purchase") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { scrollToDates += 1 }
            }
        }
        // Дата вскрытия меняет только «Закрыто ↔ Открыто»: архив, «Подарить», «Тестирую»
        // и «Постоянный уход» без спроса не трогаем (BUG-11).
        .onChange(of: product.effectiveExpiry) { _, _ in product.reminderAnchorAt = .now }
        .onChange(of: product.openingDate) { _, date in
            if date != nil {
                if product.state == .closed || product.state == .purchased { product.state = .open }
            } else if product.state == .open {
                product.state = .closed
            }
        }
        .modifier(ProductPhotoMenu(isPresented: $showsPhotoOptions, photo: product.photoData,
                                   query: WebPhoto.query(brand: product.brand, name: product.name),
                                   onPhoto: { changePhoto(to: $0, message: L("Фото изменено")) },
                                   onDelete: { changePhoto(to: nil, message: L("Фото удалено")) }))
        .sheet(isPresented: $showsReminders) { ProductReminderSheet(product: product) }
        .sheet(isPresented: $showsPro) { ProInfoView() }
        // Сменили тип на «Кисти» из раздела «Сроки»: его больше нет (R24-3).
        .onChange(of: product.isBrush) { _, _ in
            if !sections.contains(section) { section = .main }
        }
        .onChange(of: reminderSignature) { _, _ in
            ExpiryReminders.shared.scheduleSoon(context: modelContext)
        }
        // У средства появился или поменялся срок, а уведомления ещё не разрешали — Спун спросит.
        .onChange(of: product.effectiveExpiry) { _, expiry in
            if expiry != nil, product.isOnShelf, product.reminderEnabled { ReminderPermissionPrompt.shared.offerIfNeeded() }
        }
        .task(id: saveSignature) {
            // Небольшая пауза: пока печатают, не пишем на диск на каждую букву.
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, modelContext.hasChanges else { return }
            try? modelContext.save()
        }
        .onChange(of: focusedField) { _, _ in if modelContext.hasChanges { try? modelContext.save() } }
        .onDisappear { if modelContext.hasChanges { try? modelContext.save() } }
        .sheet(isPresented: $showsShadePicker) {
            ShadePickerSheet(shade: $product.shade, shadeHex: $product.shadeHex)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-open-shade"), isMakeup { showsShadePicker = true }
            if ProcessInfo.processInfo.arguments.contains("-open-reminder") { showsReminders = true }
            if ProcessInfo.processInfo.arguments.contains("-card-edit-expiry") { editingDate = .expiry }
            if ProcessInfo.processInfo.arguments.contains("-card-scroll-dates") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { scrollToDates += 1 }
            }
            if ProcessInfo.processInfo.arguments.contains("-card-scroll-metrics")
                || ProcessInfo.processInfo.arguments.contains("-card-scroll-reminder") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { scrollToMetrics += 1 }
            }
        }
    }

    // MARK: - Разделы карточки

    private var sectionBinding: Binding<CardSection> {
        Binding(get: { section }, set: { go(to: $0) })
    }

    private func go(to target: CardSection) {
        guard target != section, sections.contains(target) else { return }
        if scrollY > 0.5 { keepsSectionHeight = true }
        sectionDirection = target.rawValue > section.rawValue ? 1 : -1
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.86)) {
            section = target
            swipeOffset = 0
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private var sectionContent: some View { content(for: section) }

    /// Соседний раздел, который «выглядывает» сбоку, пока карточку тянут пальцем.
    private var peekingSection: CardSection? {
        guard swipeOffset != 0 else { return nil }
        return neighbor(swipeOffset < 0 ? 1 : -1)
    }

    /// У кисти нет раздела «Сроки».
    private var sections: [CardSection] { product.isBrush ? [.main, .rating, .purchase] : CardSection.allCases }

    private func neighbor(_ step: Int) -> CardSection? {
        guard let i = sections.firstIndex(of: section), sections.indices.contains(i + step) else { return nil }
        return sections[i + step]
    }

    @ViewBuilder private func content(for section: CardSection) -> some View {
        switch section {
        case .main:
            VStack(spacing: 16) {
                // Закончившемуся средству сроки, «Тестирую» и напоминание уже не нужны.
                if product.isOnShelf {
                    if product.isBrush {
                        HStack(spacing: 12) { openedTile; ratingTile }.frame(height: 72)
                    } else {
                        tiles
                        if product.isOpened { remainingCard }
                    }
                    completionCard
                    mainCard
                }
                extraCard
            }
        case .dates:
            VStack(spacing: 16) {
                if product.isOnShelf { reminderCard }
                datesCard
            }
        case .rating:
            VStack(spacing: 16) {
                ProductMetricsView(product: product)
            }
        case .purchase:
            VStack(spacing: 16) {
                purchaseCard
                if showsPackHistory { packsCard }
            }
        }
    }

    /// Текущий раздел; свайп вбок тянет его за пальцем и перелистывает на соседний.
    private var sectionPages: some View {
        sectionContent
            .id(section)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: sectionDirection > 0 ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: sectionDirection > 0 ? .leading : .trailing).combined(with: .opacity)))
            .offset(x: swipeOffset)
            .overlay(alignment: .top) {
                if let peek = peekingSection {
                    let page = UIScreen.main.bounds.width - 24
                    content(for: peek)
                        .offset(x: swipeOffset + (swipeOffset < 0 ? page : -page))
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .contentShape(Rectangle())
            // QA run 9, B1: свайп разделов — UIKit-жест на самой прокрутке, начинается только при явно
            // горизонтальном движении (|dx| > 2·|dy|). Вертикальный, косой и быстрый флик всегда у прокрутки.
            .background {
                SectionSwipeArea(
                    onChanged: { dx in
                        let atEdge = (dx > 0 && section == .main) || (dx < 0 && section == sections.last)
                        swipeOffset = atEdge ? dx * 0.25 : dx * 0.85
                    },
                    onEnded: { predicted in
                        if predicted < -90, let next = neighbor(1) {
                            go(to: next)
                        } else if predicted > 90, let previous = neighbor(-1) {
                            go(to: previous)
                        } else {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { swipeOffset = 0 }
                        }
                    }
                )
            }
    }

    // MARK: - Шапка

    /// Кнопки над фото — белые круги в прозрачной панели навигации. Когда название уходит под панель,
    /// оно плавно появляется между ними, с мини-фото (r15).
    @ToolbarContentBuilder private var barButtons: some ToolbarContent {
        if #available(iOS 26.0, *) {
            // Свои белые круги вместо системного стекла, чтобы не было двойной подложки.
            ToolbarItem(placement: .topBarLeading) { backButton }.sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .principal) { barTitle }
            ToolbarItem(placement: .topBarTrailing) { moreMenu }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { backButton }
            ToolbarItem(placement: .principal) { barTitle }
            ToolbarItem(placement: .topBarTrailing) { moreMenu }
        }
    }

    private var backButton: some View {
        Button { dismiss() } label: { CoverCircleLabel(systemName: "chevron.left") }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Назад"))
    }

    private var barTitle: some View {
        HStack(spacing: 8) {
            ProductThumb(product: product, size: CGSize(width: 28, height: 28), radius: 9, showsBackdrop: true)
                .scaleEffect(0.8 + 0.2 * headerTitleProgress)
            Text(product.displayName)
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .opacity(headerTitleProgress)
        .offset(y: (1 - headerTitleProgress) * 8)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// Лист под панелью навигации: цвет строки состояния больше не зависит от фото.
    private var sheetUnderBar: Bool { scrollY >= heroHeight - 12 }

    /// Тёмное фото — светлые часы, светлое — тёмные. Без фото заглушка следует теме, схему не задаём.
    private var heroScheme: ColorScheme? {
        guard let data = product.photoData else { return nil }
        return CollectionCover.isDark(photo: data) ? .dark : .light
    }

    private var headerMaterialProgress: Double {
        Double(min(max((scrollY - (heroHeight - 30)) / 30, 0), 1))
    }

    private var headerTitleProgress: Double {
        Double(min(max((scrollY - (heroHeight + 60)) / 30, 0), 1))
    }



    private var moreMenu: some View {
        Menu {
            if !product.isOnShelf {
                Button { showsBuyAgain = true } label: {
                    Label(L("Купить снова"), systemImage: "arrow.triangle.2.circlepath")
                }
                if product.canReturnToShelf {
                    Button {
                        returnToShelf()
                    } label: {
                        Label(L("Вернуть на полку"), systemImage: "arrow.uturn.backward")
                    }
                }
                if product.state == .refill {
                    Button {
                        withAnimation(.snappy) { product.discardWithUndo() }
                        try? modelContext.save()
                    } label: {
                        Label(L("Выбросить"), systemImage: "trash")
                    }
                }
            } else {
            Menu {
                ForEach(product.isBrush ? [ProductState.closed, .open, .refill, .toGift, .archived] : ProductState.selectableCases) { status in
                    Button {
                        setState(status)
                    } label: {
                        if product.state == status {
                            Label(stateTitle(status), systemImage: "checkmark")
                        } else {
                            Label(stateTitle(status), systemImage: status.systemImage)
                        }
                    }
                }
            } label: {
                Label(L("Статус: \(stateTitle(product.state))"), systemImage: product.state.systemImage)
            }
            // 20.12: выбросить с полки сразу, не через «Закончилось».
            Button(role: .destructive) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { asksDiscard = true }
            } label: {
                Label(L("Выбросить"), systemImage: "trash.slash")
            }
            }
            Button {
                showsEdit = true
            } label: {
                Label(L("Изменить"), systemImage: "pencil")
            }
            Button {
                showsCollections = true
            } label: {
                Label(L("В подборку"), systemImage: "square.stack.3d.up")
            }
            Button {
                addSpare()
            } label: {
                Label(L("Ещё одна такая"), systemImage: "plus.square.on.square")
            }
            if let shareImage {
                ShareLink(item: shareImage, preview: SharePreview(product.displayName, image: shareImage)) {
                    Label(L("Поделиться"), systemImage: "square.and.arrow.up")
                }
            }
            Divider()
            Button(role: .destructive) { showsDeleteConfirm = true } label: {
                Label(L("Удалить средство"), systemImage: "trash")
            }
        } label: {
            CoverCircleLabel(systemName: "ellipsis")
        }
        .accessibilityLabel(L("Ещё"))
    }

    // MARK: - Фото и название

    /// r32: фото во всю ширину от верха экрана, без рамки. Лежит под содержимым прокрутки;
    /// при оттягивании вниз растягивается, чтобы сверху не появлялся фон (как обложка подборки).
    private func heroCover(width: CGFloat, height: CGFloat, topInset: CGFloat) -> some View {
        let pull = max(-scrollY, 0)
        // Без фото: кнопка «Добавить фото» стоит на 26…66 pt ниже середины обложки. Тает на последних 40 pt
        // перед панелью навигации, под часы не попадает (R15-13).
        let fadeStart: CGFloat = height / 2 + 26 - topInset - 40
        let faded: CGFloat = min(max((scrollY - max(fadeStart, 0)) / 40, 0), 1)
        return CardCoverImage(photoData: product.photoData, icon: product.typeSymbol,
                              placeholderOpacity: product.photoData == nil ? 1 - Double(faded) : 1,
                              // Сверху часы, снизу 34 pt обложки уходят под лист.
                              photoInsets: EdgeInsets(top: topInset + 6, leading: 0, bottom: 34 + 14, trailing: 0))
            .frame(width: width, height: height + pull)
            .clipped()
            .offset(y: -topInset - pull)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Прозрачная область над фото: значки, кнопка камеры у нижнего правого края над листом,
    /// двойной тап — «Любимое». Без фото вся область открывает выбор фото.
    private func heroTouchArea(height: CGFloat) -> some View {
        let customIcons = customBadges.filter { product.customBadgeIDs.contains($0.id) }.map(\.systemImage)
        return Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                product.isFavorite = true
                Haptics.selection()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { heartBurst = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    withAnimation(.easeOut(duration: 0.35)) { heartBurst = false }
                }
            }
            .onTapGesture { if product.photoData == nil { showsPhotoOptions = true } }
            .accessibilityElement()
            .accessibilityLabel(product.photoData == nil ? L("Добавить фото") : L("Фото средства"))
            .accessibilityAddTraits(product.photoData == nil ? .isButton : .isImage)
            .accessibilityAction(named: L("В любимое")) { product.isFavorite = true }
            .overlay(alignment: .topLeading) {
                if !(product.activeMarks.isEmpty && customIcons.isEmpty) {
                    PhotoMarksRow(product: product, customIcons: customIcons)
                        .accessibilityElement(children: .combine)
                        .padding(.leading, 24)
                        .padding(.top, 8)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                // Фото меняется только этой кнопкой: одиночное нажатие по фото ничего не делает.
                if product.photoData != nil {
                    Button { showsPhotoOptions = true } label: {
                        Image(systemName: "camera")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x16141C))
                            .frame(width: 40, height: 40)
                            .background(Color.white, in: Circle())
                            .shadow(color: Color(hex: 0x142828, opacity: 0.08), radius: 3, y: 1)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Изменить фото"))
                    .padding(.trailing, 22)
                    .padding(.bottom, 12)
                }
            }
            .overlay {
                Image(systemName: "heart.fill")
                    .font(.system(size: 92, weight: .regular))
                    .foregroundStyle(Color.heartOn)
                    .shadow(color: .white.opacity(0.9), radius: 14)
                    .scaleEffect(heartBurst ? 1 : 0.4)
                    .opacity(heartBurst ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }

    /// Новое фото или удаление. Сохраняем сразу (QA run 10, B3), прежнее фото возвращает «Отменить» (QA X12).
    private func changePhoto(to data: Data?, message: String) {
        let saved = product.photoData
        product.photoData = data
        try? modelContext.save()
        renderShareImage()
        guard saved != nil else { return }
        UndoCenter.shared.offer(message) {
            product.photoData = saved
            try? modelContext.save()
            renderShareImage()
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(product.displayName)
                .font(.display(size: 30))
                .lineLimit(3)
                .foregroundStyle(Color.bloomInk)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(([product.brand, categoryTitle] + (product.quantity > 1 ? [L("\(product.quantity) шт.")] : [])
                   + [product.volumeText].compactMap { $0 })
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.app(size: 15))
                .foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.leading)
            if let line = product.priceShopLine {
                Text(line)
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .lineLimit(1)
                    .accessibilityLabel(L("Цена и магазин: \(line)"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - «Дополнить карточку» (r32)

    private enum CompletionItem: String, CaseIterable, Identifiable {
        case pao, expiry, price, volume, shade, photo
        var id: String { rawValue }
        var title: String {
            switch self {
            case .pao: L("Срок после вскрытия")
            case .expiry: L("Годен до")
            case .price: L("Цена и магазин")
            case .volume: L("Объём")
            case .shade: L("Оттенок")
            case .photo: L("Фото")
            }
        }
    }

    /// Что вообще можно дополнить у этого средства: оттенок только у косметички, цена и магазин не у подарка.
    private var completionItems: [CompletionItem] {
        CompletionItem.allCases.filter { item in
            switch item {
            case .shade: isMakeup && !product.isBrush
            case .pao, .expiry, .volume: !product.isBrush
            case .price: !product.isBrandGift
            default: true
            }
        }
    }

    private func isFilled(_ item: CompletionItem) -> Bool {
        switch item {
        case .pao: product.paoMonths > 0
        case .expiry: product.expiryDate != nil
        case .price: product.price != nil || !product.shop.trimmingCharacters(in: .whitespaces).isEmpty
        case .volume: product.volumeValue != nil
        case .shade: !product.shade.isEmpty || !product.shadeHex.isEmpty
        case .photo: product.photoData != nil
        }
    }

    /// После быстрого добавления: чего не хватает, по одному полю. Всё заполнено или блок скрыт — его нет.
    @ViewBuilder private var completionCard: some View {
        let items = completionItems
        let missing = items.filter { !isFilled($0) }
        if !product.hidesCompletionHints, !missing.isEmpty {
            let done = items.count - missing.count
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Text(L("Дополнить карточку")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text(L("\(done) из \(items.count)")).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                        .monospacedDigit()
                        .accessibilityLabel(L("Заполнено \(done) из \(items.count)"))
                    Button {
                        withAnimation(.snappy) { product.hidesCompletionHints = true }
                        try? modelContext.save()
                        UndoCenter.shared.offer(L("Блок «Дополнить карточку» скрыт")) {
                            withAnimation(.snappy) { product.hidesCompletionHints = false }
                            try? modelContext.save()
                        }
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.bloomMuted)
                            .frame(width: 28, height: 28)
                            .background(Color.bloomCanvas, in: Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, -8)
                    .accessibilityLabel(L("Скрыть блок «Дополнить карточку»"))
                }
                .frame(height: 28)
                Capsule().fill(Color.bloomLine).frame(height: 3)
                    .overlay(alignment: .leading) {
                        GeometryReader { g in
                            Capsule().fill(Color.bloomAquaLine)
                                .frame(width: g.size.width * CGFloat(done) / CGFloat(max(items.count, 1)))
                        }
                    }
                    .accessibilityHidden(true)
                FlowChips(spacing: 8) {
                    ForEach(missing) { item in completionChip(item) }
                }
                Text(L("Нажмите на пункт: откроется только одно поле"))
                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
    }

    @ViewBuilder private func completionChip(_ item: CompletionItem) -> some View {
        if item == .pao {
            // Срок после вскрытия выбирается прямо из чипа, тем же списком, что в разделе «Сроки».
            Menu {
                ForEach([3, 6, 9, 12, 18, 24, 36], id: \.self) { months in
                    Button(L("\(months) мес")) { withAnimation(.snappy) { product.paoMonths = months } }
                }
            } label: {
                completionChipLabel(item.title)
            }
            .accessibilityLabel(L("Добавить: \(item.title)"))
        } else {
            Button { fill(item) } label: { completionChipLabel(item.title) }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Добавить: \(item.title)"))
        }
    }

    private func completionChipLabel(_ title: String) -> some View {
        Text("+ \(title)")
            .font(.app(size: 14, weight: .medium))
            .foregroundStyle(Color.bloomInk)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(Color.bloomCard, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.bloomLine, lineWidth: 1))
            .contentShape(Capsule())
    }

    /// Открывает существующий редактор именно этого поля.
    private func fill(_ item: CompletionItem) {
        switch item {
        case .pao: break
        case .expiry: showsExpirySheet = true
        case .price: pendingFocus = .price; scrollToPurchase += 1
        case .volume: pendingFocus = .volume; scrollToPurchase += 1
        case .shade: showsShadePicker = true
        case .photo: showsPhotoOptions = true
        }
    }

    /// Средство из косметички: встроенный тип макияжа или своя подкатегория в разделе макияжа.
    private var isMakeup: Bool {
        if let custom = customCategories.first(where: { $0.id == product.customCategoryID }) {
            return custom.sectionKey.hasPrefix(BeautyGroup.makeup.rawValue)
        }
        return product.supportsShade
    }

    private var categoryTitle: String {
        customCategories.first { $0.id == product.customCategoryID }?.title
            ?? (product.hasCategory ? product.category.title : L("Средство"))
    }

    // MARK: - Статус

    private func stateTitle(_ state: ProductState) -> String {
        product.title(of: state)
    }

    private enum Phase: Hashable { case new, open, finished }

    private var currentPhase: Phase {
        switch product.state {
        case .archived, .finished, .gone, .refill: .finished
        default: product.state.impliesOpened ? .open : .new
        }
    }

    private var phase: Binding<Phase> {
        Binding(
            get: { currentPhase },
            set: { newValue in
                guard newValue != currentPhase else { return }
                switch newValue {
                case .new: setState(.closed)
                case .open: setState(.open)
                case .finished: finish()
                }
            }
        )
    }

    private var shelfPhase: Binding<ShelfPhase> {
        Binding(
            get: { ShelfPhase(product) },
            set: { newValue in
                switch newValue {
                case .new: phase.wrappedValue = .new
                case .open: phase.wrappedValue = .open
                case .finished: phase.wrappedValue = .finished
                }
            }
        )
    }

    private var statusSegmented: some View {
        BloomSegmented(options: [(Phase.new, L("Новое")), (.open, product.isBrush ? L("Пользуюсь") : L("Открыто")), (.finished, product.isBrush ? L("Пора обновить") : L("Закончилось"))],
                       selection: phase)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func setState(_ status: ProductState) {
        if status == .refill { finish(); return }
        // «Статус → Архив»: просто в архив, без записи упаковки как «выбросила», с «Отменить» (NEW-16).
        if status.isArchived {
            withAnimation(.snappy) { product.archiveWithUndo() }
            try? modelContext.save()
            Haptics.success()
            return
        }
        // QA run 9, B2: «Открыто → Новое» уберёт дату вскрытия — сначала вопрос.
        if product.stateChangeDropsOpening(status) { resetTarget = status; return }
        // Из «Обновить»/архива обратно на полку без «Купила снова» — просто снимаем отметку окончания.
        if !product.isOnShelf { product.finishedAt = nil }
        product.changeState(to: status)
    }

    /// «Закончилось» → «Обновить».
    private func finish() {
        let context = modelContext
        // Праздник — после тоста «Отменить» и только если не отменили (NEW-04).
        withAnimation(.snappy) {
            product.finishWithUndo {
                CelebrationCenter.shared.archived(total: Lifecycle.usedUpTotal(context: context))
            }
        }
        try? modelContext.save()
    }

    // MARK: - Закончилось: купить снова или выбросить

    private var lifecycleCard: some View {
        let refill = product.state == .refill
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(refill ? L("Купить снова?") : L("В архиве"))
                    .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text(lifecycleSubtitle).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button { showsBuyAgain = true } label: {
                    Text(L("Купить снова")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomOnAction)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.bloomAction, in: Capsule())
                }
                .buttonStyle(.plain)
                if refill {
                    Button {
                        withAnimation(.snappy) { product.discardWithUndo() }
                        try? modelContext.save()
                    } label: {
                        Text(L("Выбросить")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.bloomCanvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            // 20.12: нажала «Закончилось» случайно — вернуть как было, без новой упаковки.
            if product.canReturnToShelf {
                Button {
                    returnToShelf()
                } label: {
                    Label(L("Вернуть на полку"), systemImage: "arrow.uturn.backward")
                        .font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityHint(L("Отменит окончание: прежний статус и даты, без новой упаковки"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomCard(radius: 24, padding: 16)
    }

    private var lifecycleSubtitle: String {
        var parts: [String] = []
        // Выброшенное — «Выбросила», без обещания «вернётся с новыми датами» (QA run 10, B8).
        if product.wasDiscarded {
            parts.append(L("Выброшено \(BloomFormat.dayMonth(product.discardedAt ?? product.finishedAt ?? .now))"))
            return parts.joined(separator: " · ")
        }
        if let finished = product.finishedAt { parts.append("\(product.isBrush ? L("Пора обновить с") : L("Закончилось")) \(BloomFormat.dayMonth(finished))") }
        if product.state == .refill {
            if let left = product.daysUntilAutoArchive {
                parts.append(left == 0 ? L("сегодня уйдёт в архив") : L("в архив через \(left) \(BloomFormat.days(left))"))
            }
        } else {
            parts.append(L("карточка вернётся на полку с новыми датами"))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Сколько осталось

    private var remainingCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("Сколько осталось")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer()
                Text(AppLocale.percent(product.remainingPercent)).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            RemainingSlider(value: $product.remainingPercent) { value in
                if value == 0 { showsFinishedPrompt = true }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    // MARK: - Покупка: источник, объём, цена, магазин

    private var sourceBinding: Binding<Bool> {
        Binding(get: { product.isBrandGift }, set: { gift in
            product.isBrandGift = gift
            product.source = gift ? .brandPR : .bought
        })
    }

    private var purchaseCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text(L("Откуда")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                SourceSegmented(isGift: sourceBinding)
                    .frame(width: 190)
            }
            .frame(minHeight: 58)
            if !product.isBrush {
            divider
            HStack(spacing: 10) {
                Text(L("Объём")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                // Подсказка исчезает при фокусе: иначе курсор стоит после неё (справа), будто поле не пустое.
                TextField("", text: $volumeText, prompt: focusedField == .volume ? nil : Text(L("не указан")).foregroundStyle(Color.bloomMuted))
                    .keyboardType(.decimalPad)
                    .font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .volume)
                    .onChange(of: volumeText) { _, text in product.volumeValue = Self.number(text) }
                    .accessibilityLabel(L("Объём"))
                Menu {
                    Picker(L("Единица"), selection: $product.volumeUnit) {
                        ForEach(VolumeUnit.allCases) { Text(LD($0.rawValue)).tag($0.rawValue) }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(LD(product.volumeUnit)).font(.app(size: 15, weight: .semibold))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).accessibilityHidden(true)
                    }
                    .foregroundStyle(Color.bloomInk)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(Color.bloomCanvas, in: Capsule())
                }
                .accessibilityLabel(L("Единица объёма: \(LD(product.volumeUnit))"))
            }
            .frame(minHeight: 54)
            }
            // Ревью r10: у подарка цены и магазина нет — строки прячем (данные не стираем).
            if !product.isBrandGift {
            divider
            HStack(spacing: 10) {
                Text(L("Цена")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                TextField("", text: $priceText, prompt: focusedField == .price ? nil : Text(L("только для вас")).foregroundStyle(Color.bloomMuted))
                    .keyboardType(.decimalPad)
                    .font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .price)
                    .onChange(of: priceText) { _, text in
                        product.price = Self.number(text)
                        if product.currencyCode.isEmpty { product.currencyCode = Lifecycle.defaultCurrency }
                    }

                    .accessibilityLabel(L("Цена"))
                // Своя валюта у каждого средства; выбранная становится валютой по умолчанию для следующих.
                Menu {
                    Picker(L("Валюта"), selection: currencyBinding) {
                        ForEach(Lifecycle.currencyOptions(including: currencyCode), id: \.code) { Text($0.title).tag($0.code) }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(currencySymbol).font(.app(size: 15, weight: .semibold))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).accessibilityHidden(true)
                    }
                    .foregroundStyle(Color.bloomInk)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(Color.bloomCanvas, in: Capsule())
                }
                .accessibilityLabel(L("Валюта: \(currencySymbol)"))
            }
            .frame(minHeight: 54)
            divider
            HStack(spacing: 12) {
                Text(L("Магазин")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                TextField("", text: $product.shop, prompt: focusedField == .shop ? nil : Text(L("где купили")).foregroundStyle(Color.bloomMuted))
                    .font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .shop)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
                    .accessibilityLabel(L("Магазин"))
            }
            .frame(minHeight: 54)
            }
        }
        .padding(.horizontal, 18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private var currencyCode: String { product.currencyCode.isEmpty ? Lifecycle.defaultCurrency : product.currencyCode }
    private var currencySymbol: String { Lifecycle.symbol(for: currencyCode) }
    private var currencyBinding: Binding<String> {
        Binding(get: { currencyCode }, set: { code in
            product.currencyCode = code
        })
    }

    static func priceString(_ price: Double?) -> String {
        price.map { $0.formatted(.number.grouping(.never).precision(.fractionLength(0...2))) } ?? ""
    }

    static func number(_ text: String) -> Double? {
        let clean = text.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: "")
        guard let value = Double(clean), value > 0 else { return nil }
        return value
    }

    // MARK: - История упаковок (Pro)

    private var showsPackHistory: Bool { product.packCount > 1 || !product.packHistory.isEmpty }

    private var packsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { showsPacks.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(L("Упаковки")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    if !ProAccess.isPro { ProTag() }
                    Spacer(minLength: 8)
                    Text(packSummary).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                    Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.bloomChevron)
                        .rotationEffect(.degrees(showsPacks ? 90 : 0))
                }
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showsPacks {
                if ProAccess.isPro {
                    // Текущая упаковка — первой строкой, с её ценой (1.2 (17)).
                    if product.isOnShelf {
                        divider
                        packRow(number: product.packCount,
                                dates: L("с \(BloomFormat.dayMonthShort(product.currentPackStart))"),
                                note: L("сейчас"), price: product.isBrandGift ? nil : product.priceText)
                    }
                    ForEach(product.packHistory.sorted { $0.number > $1.number }, id: \.number) { pack in
                        divider
                        packRow(number: pack.number,
                                dates: "\(BloomFormat.dayMonthShort(pack.start)) – \(BloomFormat.dayMonthShort(pack.end))",
                                note: pack.discarded ? L("выброшено") : (pack.days < 1 ? L("меньше дня") : L("хватило на \(pack.days) \(BloomFormat.days(pack.days))")),
                                price: pack.priceText)
                    }
                    if let average = product.averagePackDays {
                        divider
                        Text(L("В среднем упаковки хватает на ~\(average) \(BloomFormat.days(average))"))
                            .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                            .padding(.vertical, 12)
                    }
                } else {
                    divider
                    Text(L("История упаковок и сколько хватило каждой доступны в Pro"))
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .padding(.vertical, 12)
                }
            }
        }
        .padding(.horizontal, 18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    /// Строка упаковки: номер, даты, сколько хватило и цена (если указана).
    private func packRow(number: Int, dates: String, note: String, price: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(L("\(number)-я")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .frame(width: 36, alignment: .leading)
            Text(dates).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                .lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(note).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                if let price {
                    Text(price).font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomInk)
                }
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    /// Дни текущей упаковки — от её покупки или вскрытия; средний срок прошлых — внизу списка (QA: «~106 дн»).
    private var packSummary: String { product.packSummary() }

    /// Фон карточки — ровный цвет экрана, без цвета средства (1.2 (18)).
    private var cardBackground: some View {
        Color.bloomCanvas.ignoresSafeArea()
    }

    // MARK: - Плитки: аура срока + две белые

    private var tiles: some View {
        HStack(spacing: 12) {
            expiryTile
            VStack(spacing: 12) {
                openedTile
                ratingTile
            }
            .frame(width: 140)
        }
        .frame(height: 144)
    }

    private func whiteTile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(PastelAuraFill(cornerRadius: 24))
            .bloomCardShadow()
    }

    private func tileLabel(_ text: String) -> some View {
        Text(text).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted).lineLimit(1).minimumScaleFactor(0.8)
    }

    private func tileValue(_ text: String, color: Color = .bloomInk) -> some View {
        Text(text).font(.app(size: 17, weight: .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
    }

    private var openedTile: some View {
        whiteTile {
            if let opened = product.openingDate {
                let calendar = Calendar.current
                let days = max(calendar.dateComponents([.day], from: calendar.startOfDay(for: opened),
                                                       to: calendar.startOfDay(for: .now)).day ?? 0, 0)
                tileValue(days == 0 ? L("Сегодня") : "\(days) \(BloomFormat.days(days))")
                if product.isBrush {
                    // Кисть не «открыта»: считаем от первого использования.
                    Text(days == 0 ? L("Первое использование") : L("С первого использования"))
                        .font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                        .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                } else {
                    tileLabel(L("Открыта"))
                }
            } else {
                tileValue(product.isBrush ? L("Новая") : L("Нет"))
                tileLabel(product.isBrush ? L("Ещё не в деле") : L("Не вскрыта"))
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var expiryTile: some View {
        // QA неудобство 7: срок не указан — нейтральная белая плитка, без тревожной ауры.
        if product.effectiveExpiry == nil {
            whiteTile { expiryTileContent }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(expiryAccessibility)
        } else if scheme == .light {
            // 01.01: днём плитка срока с мягким переливом аква в лаванду; у краёв светлее, чтобы не сливалась с тенью.
            expiryTileContent
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
                    shape.fill(LinearGradient(colors: [Color(hex: 0xD9F0EF), Color(hex: 0xE3E4F8)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(shape.strokeBorder(Color.white.opacity(0.85), lineWidth: 10).blur(radius: 7))
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(Color.white, lineWidth: 1))
                }
                .bloomCardShadow()
                .frame(maxHeight: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(expiryAccessibility)
        } else {
            ShaderTile(shader: .compact, radius: 30, padding: 0, neon: true) { expiryTileContent }
                .frame(maxHeight: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(expiryAccessibility)
        }
    }

    private var expiryTileContent: some View {
        let days = product.daysUntilExpiry
        let neutral = product.effectiveExpiry == nil
        return VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(days.map { $0 < 0 } == true ? L("Срок вышел") : L("До конца срока"))
                        .font(.app(size: 13, weight: .medium)).foregroundStyle(neutral || scheme == .light ? Color.bloomMuted : Color.bloomAuraText)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    if let days, days >= 0, days <= 7 { ExpiryChip(tone: .soon, text: L("Срочно")) }
                }
                .frame(height: 24)
                Spacer(minLength: 4)
                if let days, days >= 0 {
                    HStack(alignment: .bottom, spacing: 8) {
                        if days == 0 {
                            Text(L("Сегодня")).font(.app(size: 22, weight: .semibold))
                        } else {
                            DotNumber(text: "\(days)", size: days > 999 ? 26 : (days > 99 ? 34 : 46))
                            Text(BloomFormat.days(days)).font(.app(size: 15, weight: .semibold))
                                .padding(.bottom, -3)
                        }
                    }
                } else if let date = product.effectiveExpiry {
                    ExpiryChip(tone: .expired, text: BloomFormat.dayMonthShortYear(date))
                } else {
                    Text(L("Не указан")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                }
                Spacer(minLength: 4)
                if !neutral {
                    TickRuler(mark: days.map { 1 - min(max(Double($0), 0) / 30, 1) } ?? 0, gap: 3.5, onCard: true)
                }
            }
            .padding(.horizontal, neutral ? 0 : 16)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .frame(maxHeight: .infinity, alignment: .topLeading)
    }

    private var expiryAccessibility: String {
        guard let days = product.daysUntilExpiry else { return L("Срок не указан") }
        if days < 0 { return L("Срок вышел") }
        if days == 0 { return L("Срок истекает сегодня") }
        return L("До конца срока \(days) \(BloomFormat.days(days))")
    }

    /// Плитка оценки: значение и пять точек — по точкам можно сразу оценить, остальное ведёт к показателям.
    private var ratingTile: some View {
        whiteTile {
            Button {
                scrollToMetrics += 1
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    tileValue(product.rating > 0 ? "\(product.rating),0" : "–")
                    tileLabel(product.rating > 0 ? L("оценка") : L("оценить"))
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(L("Перейти к оценке и показателям"))
            RatingStars(value: product.rating, size: 15, spacing: 0, title: L("Общая оценка"), showsSpoon: true) { value in
                withAnimation(.snappy) { product.rating = value }
            }
            .frame(height: 26)
        }
    }

    // MARK: - Основная карточка

    private var mainCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Тестирую")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text(L("Пробую новое средство. Потом отмечу, подошло ли"))
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle(L("Тестирую"), isOn: testingBinding)
                    .toggleStyle(InkToggleStyle())
            }
            .padding(.vertical, 8)
            .frame(minHeight: 54)
            divider

            HStack(spacing: 12) {
                Text(L("Где лежит")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .fixedSize()
                TextField("", text: $product.storageLocation,
                          prompt: focusedField == .location ? nil : Text(L("Не указано")).foregroundStyle(Color.bloomChevron))
                    .font(.app(size: 15))
                    // QA неудобство 8: значение — тёмное, подсказка «Не указано» — светло-серая, не путаются.
                    .foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .location)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
                    .accessibilityLabel(L("Где лежит"))
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 54)
            .contentShape(Rectangle())
            .onTapGesture { focusedField = .location }

            if isMakeup, !product.isBrush {
                divider
                ShadeRow(shade: product.shade, shadeHex: product.shadeHex) { showsShadePicker = true }
            }
        }
        .padding(.horizontal, 18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    /// Напоминание о сроке — в разделе «Сроки», над датами.
    private var reminderCard: some View {
        VStack(spacing: 0) {
            // NotificationsView — самостоятельный экран со своим NavigationStack: открываем листом.
            // Раньше он пушился в стек карточки (стек в стеке) — на устройстве это роняло приложение.
            // Без Pro напоминания не ставятся — не обещаем дату, показываем замок Pro (NEW-05).
            Button { if ProAccess.isPro { showsReminders = true } else { showsPro = true } } label: {
                HStack(spacing: 12) {
                    Text(L("Напоминание")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer(minLength: 8)
                    if ProAccess.isPro {
                        Text(reminderValue).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                    } else {
                        Image(systemName: "lock.fill").accessibilityHidden(true).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.bloomMuted)
                        ProTag()
                    }
                    Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                }
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    /// Заметка, дорожная косметичка, последнее использование.
    private var extraCard: some View {
        VStack(spacing: 0) {
            if let lastUsedText {
                // Сведение, а не действие: не путать с кнопкой «Использовала сегодня» внизу (QA W7).
                HStack {
                    Text(L("Последний раз")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer()
                    Text(lastUsedText).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                }
                .frame(minHeight: 54)
                .accessibilityElement(children: .combine)
                divider
            }

            HStack(alignment: .top, spacing: 12) {
                TextField("", text: $product.reviewText,
                          prompt: Text(L("Добавить заметку")).foregroundStyle(Color.bloomInk), axis: .vertical)
                    .lineLimit(1...8)
                    .font(.app(size: 15, weight: product.reviewText.isEmpty ? .semibold : .regular))
                    .foregroundStyle(Color.bloomInk)
                    .focused($focusedField, equals: .note)
                    .accessibilityLabel(L("Заметка"))
                if product.reviewText.isEmpty {
                    Image(systemName: "plus").font(.system(size: 15, weight: .medium)).foregroundStyle(Color.bloomChevron)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 17)
            .contentShape(Rectangle())
            .onTapGesture { focusedField = .note }
            divider

            // Подборки на карточке — текстовой строкой «В подборках: …», не значком.
            // «Поездка» встроена и бесплатна, поэтому отметки Pro на строке нет.
            Button { showsCollections = true } label: {
                HStack(spacing: 12) {
                    let names = r24Collections.filter { !$0.isArchived && $0.contains(product) }.map(\.name)
                    Group {
                        if names.isEmpty {
                            Text(L("Добавить в подборку")).font(.app(size: 15, weight: .semibold)).foregroundColor(Color.bloomInk)
                        } else {
                            Text(L("В подборках: ")).font(.app(size: 15, weight: .semibold)).foregroundColor(Color.bloomInk)
                            + Text(names.joined(separator: ", ")).font(.app(size: 15)).foregroundColor(Color.bloomMuted)
                        }
                    }
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                }
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private var divider: some View { Rectangle().fill(Color.bloomLine).frame(height: 1) }

    private func rowIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(Color.bloomInk.opacity(0.75))
            .frame(width: 24)
            .accessibilityHidden(true)
    }

    private func infoRow(icon: String, title: String, trailing: String?, chevron: Bool = false) -> some View {
        HStack(spacing: 12) {
            rowIcon(icon)
            Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
            }
            if chevron {
                Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private var testingBinding: Binding<Bool> {
        Binding(
            get: { product.state == .testing || product.state == .inUse },
            set: { on in
                if on {
                    product.stateBeforeTesting = product.state.rawValue
                    product.changeState(to: .testing)
                } else {
                    // Возвращаем прежний статус («Постоянный уход» не теряется, BUG-10).
                    let previous = ProductState(rawValue: product.stateBeforeTesting)
                    let back: ProductState = (previous?.isActive == true && previous != .testing) ? previous! : .open
                    product.changeState(to: back.impliesOpened || back == .closed ? back : .open)
                    product.stateBeforeTesting = ""
                }
                Haptics.selection()
            }
        )
    }

    private var lastUsedText: String? {
        product.lastUsedAt.map { BloomFormat.daysAgo($0) }
    }

    private var reminderValue: String {
        guard product.reminderEnabled else { return L("Выкл") }
        guard product.effectiveExpiry != nil else { return L("Нет срока") }
        guard let date = ExpiryReminders.fireDate(for: product) else {
            return product.daysUntilExpiry == 0 ? L("Срок сегодня") : L("Срок прошёл")
        }
        return BloomFormat.dateTime(date)
    }

    // MARK: - Сроки и даты (функции старого экрана)

    /// Даты бесплатны. Значение справа, как у «Где лежит»; нажатие ставит дату и открывает календарь,
    /// «Убрать дату» — очищает.
    private var datesCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("Сроки и даты")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .padding(.top, 16).padding(.bottom, 4)
            dateRow(.purchase, title: L("Дата покупки"), date: $product.purchaseDate, empty: L("Не указана"))
            divider
            dateRow(.opening, title: L("Дата вскрытия"), date: $product.openingDate, empty: L("Не вскрыто"))
            if let warning = Lifecycle.openingBeforePurchaseWarning(opening: product.openingDate, purchase: product.purchaseDate) {
                SoftDateWarning(text: warning).padding(.bottom, 10)
            }
            divider
            dateRow(.expiry, title: L("Годен до"), date: $product.expiryDate, empty: L("Не указан"))
            divider
            Menu {
                Picker(L("После вскрытия"), selection: $product.paoMonths) {
                    Text(L("Не указано")).tag(0)
                    ForEach([3, 6, 9, 12, 18, 24, 36], id: \.self) { Text(L("\($0) мес")).tag($0) }
                }
            } label: {
                BloomValueRow(title: L("После вскрытия"),
                              value: product.paoMonths > 0 ? L("\(product.paoMonths) мес") : L("Не указано"),
                              subtitle: product.paoExpiryDate.map { L("годно до \(BloomFormat.dayMonthShortYear($0))") })
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private func dateRow(_ field: DateField, title: String, date: Binding<Date?>, empty: String) -> some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy) {
                    if editingDate == field {
                        editingDate = nil
                    } else {
                        // QA X2: раскрыть строку — только посмотреть; дату ставит явный выбор в календаре.
                        editingDate = field
                    }
                }
            } label: {
                BloomValueRow(title: title, value: date.wrappedValue.map { $0.ruLong } ?? empty,
                              chevronRotated: editingDate == field)
            }
            .buttonStyle(.plain)
            if editingDate == field {
                HStack {
                    BloomCompactDatePicker(title: title,
                                           selection: Binding(get: { date.wrappedValue ?? (field == .expiry ? (Calendar.current.date(byAdding: .year, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? .now) : .now) }, set: { date.wrappedValue = $0 }),
                                           upTo: field == .expiry ? nil : .now,
                                           emptyTitle: date.wrappedValue == nil ? L("Выбрать дату") : nil,
                                           requiresPick: field == .expiry && date.wrappedValue == nil)
                    Spacer()
                    if date.wrappedValue != nil {
                    Button {
                        withAnimation(.snappy) {
                            date.wrappedValue = nil
                            editingDate = nil
                        }
                    } label: {
                        Text(L("Убрать дату"))
                            .font(.app(size: 13, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(Color.bloomCanvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 12)
            }
        }
    }

    // MARK: - Нижняя кнопка

    private var usedTodayButton: some View {
        Button {
            // 1.2 (19): повторное нажатие снимает сегодняшнюю отметку; у «Нового» — сначала вопрос.
            if product.usedToday {
                product.unmarkUsedWithUndo(on: .now)
            } else if product.usageWillOpen {
                showsOpenConfirm = true
            } else {
                product.markUsedWithUndo()
            }
        } label: {
            HStack(spacing: 8) {
                // Галочка «Использовано»: мята (ночью оливка на молочной кнопке).
                Image(systemName: "checkmark").accessibilityHidden(true).foregroundStyle(Color.bloomActionAccent)
                Text(product.usedToday ? L("Отмечено сегодня") : L("Отметить сегодня"))
            }
        }
        // QA неудобство 5: на iOS 26 confirmationDialog стал поповером без «Не сейчас» — alert с явными кнопками.
        .alert(L("Открыть сегодня и отметить?"), isPresented: $showsOpenConfirm) {
            Button(L("Открыть и отметить")) { product.markUsedWithUndo() }
            Button(L("Не сейчас"), role: .cancel) {}
        } message: {
            Text(L("Средство ещё не вскрыто. Дата вскрытия станет сегодняшней: от неё считается срок."))
        }
        .buttonStyle(BloomPrimaryButtonStyle())
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.bloomCanvas.opacity(0), Color.bloomCanvas], startPoint: .top, endPoint: .center)
        )
        .accessibilityHint(product.usedToday ? L("Нажмите ещё раз, чтобы снять отметку") : L("Отметить, что средство использовано сегодня"))
    }

    // MARK: - Действия

    /// «Вернуть на полку»: без Pro не больше 5 в типе. «Отменить» сразу после «Закончилось» лимит не проверяет.
    private func returnToShelf() {
        guard Lifecycle.canAdd(key: product.limitKey, context: modelContext, excluding: product) else {
            showsLimit = true
            return
        }
        withAnimation(.snappy) { product.returnToShelfWithUndo() }
    }

    /// «Ещё одна такая»: закрытая копия с теми же данными, кроме дат (без Pro — с учётом лимита типа).
    private func addSpare() {
        guard Lifecycle.canAdd(key: product.limitKey, context: modelContext) else {
            showsLimit = true
            return
        }
        let copy = product.spareCopy()
        modelContext.insert(copy)
        for rating in copy.metricRatings ?? [] {
            modelContext.insert(rating)
        }
        try? modelContext.save()
        showsSpareConfirmation = true
    }

    private func renderShareImage() {
        shareImage = ShareCardView.render(
            title: product.displayName,
            subtitle: product.brand.isEmpty ? categoryTitle : product.brand,
            products: [product]
        )
    }
}

// MARK: - Перенос чипов по строкам

struct FlowChips: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Переключатель разделов карточки

enum CardSection: Int, CaseIterable, Hashable {
    case main, dates, rating, purchase

    var title: String {
        switch self {
        case .main: L("Главное")
        case .dates: L("Сроки")
        case .rating: L("Оценка")
        case .purchase: L("Покупка")
        }
    }
}

/// Капсула разделов: серо-белая дорожка, выбранный — белая «пилюля» с мягкой тенью, как «Куплено / Подарок».
/// Пилюля перетекает между разделами.
struct CardSectionBar: View {
    var sections: [CardSection] = CardSection.allCases
    @Binding var selection: CardSection
    @Namespace private var pill
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var barWidth: CGFloat = 0

    /// При крупном шрифте все подписи одного размера: по самой длинной, чтобы помещалась в свой сегмент (R14-8).
    private func labelFont(_ weight: Font.Weight) -> Font {
        guard typeSize > .large, barWidth > 0 else { return .app(size: 15, weight: weight) }
        // Дорожка: поля 3 + 3, три промежутка по 2, в сегменте поля по 6.
        let segment: CGFloat = (barWidth - 12) / CGFloat(max(sections.count, 1)) - 12
        return .appFitting(size: 15, weight: weight, titles: sections.map(\.title), width: segment)
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(sections, id: \.self) { item in
                let on = selection == item
                Button {
                    selection = item
                } label: {
                    Text(item.title)
                        .font(labelFont(on ? .semibold : .medium))
                        .foregroundStyle(on ? MarkPalette.aqua.ink : Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if on {
                                Capsule().fill(MarkPalette.aqua.soft)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { barWidth = $0 }
        .bloomSurface(Capsule())
        .bloomCardShadow()
        // QA M9 (AX5): четыре подписи в одной капсуле — потолок размера, чтобы не слипались и не упирались в край.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// Фото карточки во всю ширину или заглушка без фото. Отдельный тип с простыми полями:
/// при прокрутке картинка не декодируется заново.
private struct CardCoverImage: View {
    var photoData: Data?
    var icon: String
    var placeholderOpacity: Double = 1
    var photoInsets = EdgeInsets()

    var body: some View {
        if let photoData, let ui = UIImage(data: photoData) {
            Color.bloomPlate.overlay { WholeProductPhoto(data: photoData, image: ui, insets: photoInsets) }
        } else {
            AwaitingPhotoFill(iconSize: 40, contentOpacity: placeholderOpacity, lift: 34)
        }
    }
}

/// iOS 26+: система размывает содержимое под панелью навигации; на фото средства это не нужно.
private struct CardNoTopScrollEdgeEffect: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectHidden(true, for: .top)
        } else {
            content
        }
    }
}
