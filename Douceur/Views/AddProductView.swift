import SwiftUI
import SwiftData
import PhotosUI

/// Добавление средства. r32, вариант А: один экран «Что добавим?» (шаг 0) — название, бренд, подсказанный тип,
/// фото и статус, сразу «Сохранить на полку». Остальное дополняется позже в карточке.
/// Шаг 1 — выбор типа в сетке (по «Изменить» или «Выбрать тип»), шаг 2 — «Заполнить подробно»:
/// разделы «Как называется?», «Когда открыли?», «Где купили?».
struct AddProductView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var brands: [Brand]
    @Query private var products: [Product]
    @Query private var customCategories: [CustomCategory]

    @State private var name = ""
    @State private var brand: String
    @State private var category: ProductCategory?
    @State private var customCategoryID: String
    @State private var showsNewSubcategory = false
    @State private var state: ProductState = .closed
    @State private var storageLocation = ""
    @State private var comment = ""
    @State private var purchaseDate: Date?
    @State private var openingDate: Date?
    @State private var askPermanentOpen = false
    @AppStorage("shop-link-tried") private var shopLinkTried = false
    /// Сколько раз средство уже взято по ссылке: без Pro бесплатно первые несколько раз.
    @AppStorage("shop-link-used") private var shopLinkUsed = 0
    @State private var expiryDate: Date?
    @State private var paoMonths = 0
    @State private var isFavorite = false
    @State private var isBrandGift = false
    @State private var needsReview = false
    @State private var isDisliked = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var showsNoCamera = false
    @State private var showsLibrary = false
    @State private var photoData: Data?
    @State private var shade = ""
    @State private var shadeHex = ""
    @State private var showsShadePicker = false
    @State private var volumeText = ""
    @State private var volumeUnit = VolumeUnit.ml.rawValue
    @State private var showsLimit = false
    @State private var showsProInfo = false
    @State private var showsDiscard = false

    // Шаги и выбор раздела
    @State private var step: Int
    /// Куда вернуться из сетки типов: на быстрый экран (0) или в подробную форму (2).
    @State private var typeReturnStep: Int
    /// Добавление началось с быстрого экрана (без подставленного типа): «назад» из подробной формы ведёт на него.
    @State private var startedQuick: Bool
    @State private var showsPhotoChoice = false
    @State private var showsShopImport = ProcessInfo.processInfo.arguments.contains("-add-shop")
    @State private var kind: AddKind
    @State private var area: BeautyArea
    @State private var editingDate: DateRow?
    // r19: разделы второго шага, цена и магазин сразу при создании.
    @State private var addSection: AddSection = .main
    @State private var priceText = ""
    @State private var currencyCode = Lifecycle.defaultCurrency
    @State private var shop = ""
    @State private var showsPurchaseDate = false
    /// Бренд, выбранный из подсказок или подтверждённый как свой: подсказки для него не показываем.
    @State private var confirmedBrand: String
    @FocusState private var focus: Field?

    private enum AddKind: Hashable { case care, makeup }
    enum AddSection: Int, CaseIterable, Hashable {
        case main, dates, purchase
        var title: String {
            switch self {
            case .main: L("Главное")
            case .dates: L("Сроки")
            case .purchase: L("Покупка")
            }
        }
    }
    private enum Field: Hashable { case name, brand, volume, comment, price, shop, storage }
    private enum DateRow: Hashable { case opened, expiry }

    /// `prefilledSection` — открыть первый шаг сразу в нужной зоне, не выбирая тип за человека (BUG-07);
    init(prefilledBrand: String = "", prefilledCategory: ProductCategory? = nil, prefilledCustomCategoryID: String = "",
         prefilledSection: ShelfSection? = nil) {
        _customCategoryID = State(initialValue: prefilledCustomCategoryID)
        _brand = State(initialValue: prefilledBrand)
        _confirmedBrand = State(initialValue: prefilledBrand)
        _category = State(initialValue: prefilledCategory)
        let hasPrefill = prefilledCategory != nil || !prefilledCustomCategoryID.isEmpty
        // r24: добавление начинается с названия и бренда (шаг 0), тип потом.
        _step = State(initialValue: hasPrefill ? 2 : 0)
        _typeReturnStep = State(initialValue: hasPrefill ? 2 : 0)
        _startedQuick = State(initialValue: !hasPrefill)
        let group = prefilledCategory?.group ?? prefilledSection?.group
        _kind = State(initialValue: group == .makeup ? .makeup : .care)
        _area = State(initialValue: prefilledCategory?.area ?? prefilledSection?.area ?? .face)
    }

    /// Что-то уже введено — крестик спросит «Не сохранять?».
    private var isDirty: Bool {
        !trimmedName.isEmpty || !trimmedBrand.isEmpty || photoData != nil || openingDate != nil || expiryDate != nil
            || !storageLocation.isEmpty || !comment.isEmpty || !volumeText.isEmpty || !priceText.isEmpty || !shop.isEmpty
    }

    var body: some View {
        ZStack {
            BloomBackground()
            if step == 0 {
                stepZero.transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .leading)))
            } else if step == 1 {
                stepOne.transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
            } else {
                stepTwo.transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .trailing)))
            }
        }
        // r14: прокрученный заголовок не просвечивает под часами.
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        // «Готово» над клавиатурой — у цифровых полей (цена, объём) и комментария: у названия и бренда
        // есть своя клавиша, а плавающая кнопка закрывала бы подсказки брендов (QA run 8, B3).
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if focus == .price || focus == .volume || focus == .comment {
                    Spacer()
                    Button { focus = nil } label: {
                        Text(L("Готово")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    }
                }
            }
        }
        .onAppear {
            syncSectionFromCustomCategory()
            // Форму открыли сразу с типом, в котором мест нет: сначала выбор другого типа.
            if hasSelection, isFull(category, custom: customCategoryID) {
                category = nil
                customCategoryID = ""
                typeReturnStep = 2
                step = 1
            }
            // Для проверки в симуляторе: открыть первый шаг даже с подставленным типом.
            if ProcessInfo.processInfo.arguments.contains("-add-step1") { step = 1; typeReturnStep = 2; startedQuick = false }
            if ProcessInfo.processInfo.arguments.contains("-add-limit") { showsLimit = true }
            // Только для снимков r19: раздел второго шага, заполненная форма, открытый календарь покупки.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-add-section"), i + 1 < args.count, let n = Int(args[i + 1]),
               let section = AddSection(rawValue: n) { addSection = section }
            if args.contains("-add-demo") {
                name = "Noni Energy Ampoule"; brand = "celimax"; confirmedBrand = brand
                paoMonths = 12; state = .open; openingDate = Calendar.current.date(byAdding: .day, value: -3, to: .now)
                purchaseDate = Calendar.current.date(byAdding: .day, value: -10, to: .now)
                priceText = "2 490"; currencyCode = "RUB"; shop = L("Летуаль"); volumeText = "30"
                isFavorite = true; storageLocation = L("Ванная · верхняя полка")
            }
            if args.contains("-add-open-date") { showsPurchaseDate = true }
        }
        .sheet(isPresented: $showsLimit) { ProLimitSheet(typeTitle: limitTypeTitle) }
        .sheet(isPresented: $showsProInfo) { ProInfoView() }
        .sheet(isPresented: $showsPurchaseDate) {
            DateSheet(title: isBrandGift ? L("Дата получения") : L("Дата покупки"),
                      selection: Binding(get: { purchaseDate ?? Calendar.current.startOfDay(for: .now) },
                                         set: { purchaseDate = $0 }),
                      range: nil, upTo: .now)
        }
        .sheet(isPresented: $showsDiscard) {
            DiscardConfirmSheet { dismiss() }
        }
        .interactiveDismissDisabled(isDirty)
        .modifier(ProductPhotoMenu(isPresented: $showsPhotoChoice, photo: photoData,
                                   query: WebPhoto.query(brand: brand, name: name),
                                   onPhoto: { photoData = $0 }, onDelete: { photoData = nil }))
        .sheet(isPresented: $showsShopImport) { ShopImportSheet(onProduct: fill) }
        // Камера и галерея общие для всех шагов.
        .photosPicker(isPresented: $showsLibrary, selection: $photoItem, matching: .images)
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { image in
                if let prepared = ProductPhoto.prepared(image) { photoData = prepared }
            }
            .ignoresSafeArea()
        }
        .alert(L("Камера недоступна"), isPresented: $showsNoCamera) {
            Button(L("Выбрать из галереи")) { showsLibrary = true }
            Button(L("Отмена"), role: .cancel) {}
        } message: {
            Text(L("На этом устройстве нет камеры. Фото упаковки можно выбрать из галереи."))
        }
        .onChange(of: photoItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self) {
                    photoData = ProductPhoto.prepared(data) ?? data
                }
            }
        }
        .onChange(of: state) { _, newState in
            // «Постоянный уход» сам не вскрывает: дату ставит вопрос «Открыть сегодня?».
            if newState == .permanentCare { return }
            if newState.impliesOpened {
                if openingDate == nil { openingDate = .now }
            } else if newState == .closed || newState == .awaitingTesting {
                openingDate = nil
            }
        }
        .onChange(of: openingDate) { _, date in
            if date != nil {
                if state != .testing && state != .permanentCare { state = .open }
            } else if state.impliesOpened, state != .permanentCare {
                state = .closed
            }
        }
    }

    // MARK: - Шаг 0 (r32, вариант А): быстрое добавление

    private var guess: TypeGuess.Result? {
        // В магазине название бывает коротким («Dual Barrier»), тип тогда виден только из заголовка страницы.
        // Заголовок магазина точнее, чем похожее имя на полке, поэтому он первый.
        if let shopHint, shopHint.name == name, let hit = TypeGuess.guess(name: shopHint.title, existing: []) { return hit }
        return TypeGuess.guess(name: name, existing: products)
    }
    @State private var shopHint: (name: String, title: String)?
    /// Магазин описал средство, но картинку не отдал (Sephora в ОАЭ).
    @State private var shopPhotoMissing = false

    /// Тип есть, только когда он выбран в сетке или подсказка подтверждена нажатием «Верно».
    private var quickHasType: Bool { hasSelection }

    private var stepZero: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topBar(leading: "xmark", leadingLabel: L("Закрыть")) { close() } trailing: {
                    Color.clear.frame(width: 44, height: 44)
                }
                BloomTitle(title: L("Что добавим?")).padding(.top, 4).padding(.bottom, 4)
                bloomTextField(L("Название, например «Snail 96 Mucin»"), text: $name, field: .name)
                    .submitLabel(.next)
                    .onSubmit { focus = .brand }
                bloomTextField(L("Бренд"), text: $brand, field: .brand)
                    .submitLabel(.done)
                    .onSubmit { confirmedBrand = brand; focus = nil }
                // Подсказки брендов — только пока печатают бренд: на быстром экране они не висят постоянно.
                if focus == .brand, showsBrandSuggestions, !matchingBrands.isEmpty { brandSuggestions(addsOwn: false) }
                quickTypeCard
                HStack(spacing: 10) {
                    quickPhotoCell
                    quickStatusCell
                }
                Button {
                    focus = nil
                    if shopLinksLeft == 0 { showsProInfo = true } else { shopLinkTried = true; showsShopImport = true }
                } label: {
                    HStack(spacing: 8) {
                        Label(L("Взять из магазина по ссылке"), systemImage: "link")
                            .font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        if shopLinksLeft == 0 {
                            ProTag()
                        } else if !shopLinkTried {
                            TryItLabel()
                        } else if let left = shopLinksLeft {
                            Text(L("ещё \(left) бесплатно")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                        }
                    }
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .bloomSurface(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("add-from-shop")
                .accessibilityLabel(shopLinksLeft == 0 ? L("Взять из магазина по ссылке, функция Pro") : L("Взять из магазина по ссылке"))
                Text(quickNote)
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            // Пока выбирают бренд из подсказок, кнопки не закрывают их над клавиатурой (BUG-03).
            // Вместо них закреплена строка «Добавить свой бренд»: в конце списка её прятала клавиатура (R14-5).
            if focus == .brand && showsBrandSuggestions {
                if canAddOwnBrand {
                    addOwnBrandRow
                        .padding(.horizontal, 14)
                        .padding(.vertical, 4)
                        .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                        .background(Color.bloomCanvas)
                }
            } else if !(focus != nil && !quickHasType && guess != nil) {
                // Пока печатают, а тип только подсказан, сохранить всё равно нельзя: кнопки не закрывают
                // «Верно / Другой» и возвращаются после подтверждения или когда клавиатуру убрали (R15-10).
                VStack(spacing: 0) {
                    bottomAction(title: L("Сохранить на полку"), showsArrow: false,
                                 isEnabled: !trimmedName.isEmpty && quickHasType,
                                 hint: trimmedName.isEmpty ? L("Введите название") : (guess.map { !isFull($0.category) } == true ? L("Подтвердите тип") : L("Выберите тип"))) {
                        save()
                    }
                    Button {
                        if hasSelection {
                            goTo(step: 2)
                        } else {
                            // Тип обязателен: сначала сетка типов, из неё «Дальше» в подробную форму.
                            typeReturnStep = 2
                            goTo(step: 1)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(L("Заполнить подробно")).font(.app(size: 15, weight: .semibold))
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).accessibilityHidden(true)
                        }
                        .foregroundStyle(Color.bloomInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Заполнить подробно"))
                    .padding(.bottom, 4)
                }
                .background(Color.bloomCanvas.ignoresSafeArea(edges: .bottom))
            }
        }
    }

    /// Данные со страницы магазина. Тип подскажет название, его по-прежнему подтверждает человек.
    /// Что ещё можно добавить позже: взятое со страницы магазина не перечисляем.
    private var quickNote: String {
        if shopHint == nil || shop.isEmpty { return L("Этого достаточно. Срок, цену и магазин можно добавить позже в карточке") }
        if shopPhotoMissing, photoData == nil { return L("Магазин уже вписан, но фото он не отдал. Нажмите на место фото и выберите «Найти в интернете»") }
        return L("Магазин уже вписан. Срок и цену можно добавить позже в карточке")
    }

    private var shopLinksLeft: Int? { Lifecycle.shopLinksLeft(used: shopLinkUsed, isPro: ProAccess.isPro) }

    private func fill(from page: ShopPage, photo: Data?) {
        if !ProAccess.isPro { shopLinkUsed += 1 }
        name = page.name
        shopHint = (page.name, page.typeHint)
        if !page.brand.isEmpty {
            // «Celimax» из магазина → «celimax», как бренд уже записан в приложении.
            let key = Brand.key(for: page.brand)
            brand = brands.first { $0.key == key }?.name ?? page.brand
            confirmedBrand = brand
        }
        if let photo { photoData = photo }
        shopPhotoMissing = photo == nil
        shop = page.shop
    }

    /// Подсказанный тип становится выбранным: при сохранении и при переходе в подробную форму.
    private func adoptGuess() {
        guard !hasSelection, let g = guess, !isFull(g.category) else { return }
        category = g.category
        customCategoryID = ""
        kind = g.category.group == .makeup ? .makeup : .care
        if let a = g.category.area { area = a }
    }

    private func pickType(returnTo target: Int) {
        typeReturnStep = target
        // Сетка откроется на зоне подсказанного типа.
        if !hasSelection, let g = guess {
            kind = g.category.group == .makeup ? .makeup : .care
            if let a = g.category.area { area = a }
        }
        goTo(step: 1)
    }

    /// Карточка типа: выбранный, подсказанный («Похоже на …», справа «Изменить») или строка «Выбрать тип».
    @ViewBuilder private var quickTypeCard: some View {
        if hasSelection {
            let title = customCategoryID.isEmpty ? (category.map { Self.quickTypeTitle(for: $0) } ?? selectedTypeTitle) : selectedTypeTitle
            quickTypeRow(caption: L("Тип"), title: title, accessibility: L("Тип: \(title). Изменить")) {
                selectedTypeIcon
            }
        } else if let g = guess {
            // Подсказку нужно подтвердить: «Верно» ставит тип, «Другой» открывает сетку.
            let title = Self.quickTypeTitle(for: g.category)
            let guessFull = isFull(g.category)
            HStack(spacing: 10) {
                R20IconCircle(systemName: g.category.iconName,
                              tint: ZoneTint.tint(group: g.category.group, area: g.category.area), size: 40, lightJuicy: true)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(guessFull ? L("\(Lifecycle.freeLimit) из \(Lifecycle.freeLimit) без Pro") : g.basedOn.map { L("Похоже на ваше «\($0)»") } ?? L("Похоже на")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(title).font(.app(size: 16, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .lineLimit(2).minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 4)
                Button { pickType(returnTo: 0) } label: {
                    Text(L("Другой")).font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.horizontal, 6).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Выбрать другой тип"))
                Button { if guessFull { focus = nil; showsProInfo = true } else { Haptics.selection(); adoptGuess() } } label: {
                    Text(guessFull ? "Pro" : L("Верно")).font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomOnAction)
                        .padding(.horizontal, 14).frame(minHeight: 36)
                        .background(Color.bloomAction, in: Capsule())
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(guessFull ? L("Подробнее о Pro") : L("Верно, это \(title)"))
            }
            .padding(.leading, 10)
            .padding(.trailing, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 64)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
        } else {
            Button { pickType(returnTo: 0) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.bloomInk)
                        .frame(width: 40, height: 40)
                        .background(Color.bloomCanvas, in: Circle())
                        .accessibilityHidden(true)
                    Text(L("Выбрать тип")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                        .accessibilityHidden(true)
                }
                .padding(.leading, 10)
                .padding(.trailing, 16)
                .frame(maxWidth: .infinity, minHeight: 64)
                .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Выбрать тип"))
        }
    }

    private func quickTypeRow<Icon: View>(caption: String, title: String, accessibility: String,
                                          @ViewBuilder icon: () -> Icon) -> some View {
        Button { pickType(returnTo: 0) } label: {
            HStack(spacing: 12) {
                icon().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(caption).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(title).font(.app(size: 16, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .lineLimit(2).minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                Text(L("Изменить")).font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomInk)
            }
            .padding(.leading, 10)
            .padding(.trailing, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 64)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
    }

    /// «Фото»: камера или галерея, как на шаге выбора типа.
    private var quickPhotoCell: some View {
        Button {
            focus = nil
            showsPhotoChoice = true
        } label: {
            HStack(spacing: 6) {
                if photoData != nil {
                    photoSquare(size: 32, radius: 10)
                } else {
                    Image(systemName: "camera").font(.system(size: 16, weight: .medium)).foregroundStyle(Color.bloomMuted)
                        .accessibilityHidden(true)
                }
                Text(L("Фото")).font(.app(size: 17)).foregroundStyle(photoData == nil ? Color.bloomMuted : Color.bloomInk)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if photoData != nil {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Color.bloomInk)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, photoData == nil ? 16 : 12)
            .frame(width: 132)
            .frame(minHeight: 56)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(photoData == nil ? L("Добавить фото") : L("Изменить фото"))
    }

    private var quickStatusTitle: String {
        if state == .open || (state == .closed && openingDate != nil) { return isBrush ? L("Пользуюсь") : L("Открыто") }
        return state == .closed ? L("Новое") : state.title
    }

    private var quickStatusDetail: String? {
        guard let openingDate else { return nil }
        return Calendar.current.isDateInToday(openingDate) ? L("сегодня") : BloomFormat.dayMonth(openingDate)
    }

    /// Статус: «Новое» или «Открыто сегодня». Остальные статусы и другая дата вскрытия — в подробной форме.
    private var quickStatusCell: some View {
        Menu {
            Button(L("Новое")) {
                state = .closed
                openingDate = nil
            }
            Button(isBrush ? L("Пользуюсь") : L("Открыто сегодня")) {
                openingDate = .now
                state = .open
            }
        } label: {
            HStack(spacing: 6) {
                Text(quickStatusTitle).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if let detail = quickStatusDetail {
                    Text(detail).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .accessibilityLabel(L("Статус: ") + ([quickStatusTitle] + [quickStatusDetail].compactMap { $0 }).joined(separator: " "))
    }

    // MARK: - Шаг 1

    private var stepOne: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                topBar(leading: startedQuick ? "chevron.left" : "xmark", leadingLabel: startedQuick ? L("Назад") : L("Закрыть")) {
                    // С быстрого экрана сетка типов — вложенный шаг: «назад» возвращает туда, откуда пришли.
                    if startedQuick { goTo(step: typeReturnStep == 2 && hasSelection ? 2 : 0) } else { close() }
                } trailing: {
                    NavigationLink {
                        CategoryPickerView(selection: $category, customCategoryID: $customCategoryID, fullKeys: fullKeys,
                                           otherSection: currentSection.id)
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .frame(width: 44, height: 44)
                            .bloomSurface(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Все категории и свои разделы"))
                }

                BloomTitle(title: L("Что это за средство?"))
                    .padding(.top, 4)

                BloomSegmented(options: [(AddKind.care, L("Уход")), (.makeup, L("Косметичка"))],
                               selection: $kind)
                    .onChange(of: kind) { _, newKind in
                        let areas = (newKind == .makeup ? BeautyGroup.makeup : .care).areas
                        if !areas.contains(area) { area = .face }
                    }

                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach((kind == .makeup ? BeautyGroup.makeup : .care).areas) { item in
                            // QA X3: в уходе зона бровей — «Брови и ресницы», как на полке.
                            BloomChip(title: ShelfSection(group: kind == .makeup ? .makeup : .care, area: item).shortTitle,
                                      isOn: area == item) {
                                withAnimation(.snappy) { area = item }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -24)

                if hasFullTypeInGrid {
                    // Над сеткой, чтобы причину было видно без прокрутки (R17-4).
                    HStack(spacing: 10) {
                        Text(L("Где уже \(Lifecycle.freeLimit) средств, добавить ещё можно с Pro."))
                            .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Button { showsProInfo = true } label: {
                            Text(L("О Pro")).font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                .fixedSize()
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("Подробнее о Pro"))
                    }
                    .padding(.horizontal, 4)
                }

                typeGrid

                if let outside = selectionOutsideGrid {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").accessibilityHidden(true).foregroundStyle(Color.bloomInk)
                        Text(L("Выбрано: \(outside)"))
                            .font(.app(size: 13, weight: .medium))
                            .foregroundStyle(Color.bloomInk)
                    }
                    .padding(.horizontal, 4)
                }

                scanRow
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        // Только для снимков r14: `-add-scroll-bottom` — сетка типов прокручена вниз, к своей подкатегории.
        .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("-add-scroll-bottom") ? .bottom : .top)
        .safeAreaInset(edge: .bottom) {
            // С быстрого экрана сетка возвращает на него («Готово»), иначе ведёт в подробную форму («Дальше»).
            bottomAction(title: typeReturnStep == 0 ? L("Готово") : L("Дальше"), showsArrow: typeReturnStep != 0,
                         isEnabled: hasSelection, hint: L("Выберите тип")) {
                // Тип уже выбран и в нём 5 средств — мягко предлагаем Pro до заполнения формы.
                if hasSelection, !Lifecycle.canAdd(key: limitKey, context: modelContext) {
                    showsLimit = true
                } else {
                    goTo(step: typeReturnStep == 0 ? 0 : 2)
                }
            }
        }
    }

    private var currentSection: ShelfSection {
        ShelfSection(group: kind == .makeup ? .makeup : .care, area: area)
    }

    /// Типы раздела: сначала основные, затем свои категории, в конце «Другое».
    private var gridCategories: [ProductCategory] {
        currentSection.categories
    }

    private var gridCustom: [CustomCategory] {
        customCategories.filter { $0.sectionKey == currentSection.id }
    }

    private var hasFullTypeInGrid: Bool {
        let full = fullKeys
        guard !full.isEmpty else { return false }
        let keys = (gridCategories + [.other]).map { Lifecycle.limitKey(category: $0, customCategoryID: "", section: currentSection.id) }
            + gridCustom.map { Lifecycle.limitKey(category: nil, customCategoryID: $0.id) }
        return keys.contains(where: full.contains)
    }

    private var selectionOutsideGrid: String? {
        if !customCategoryID.isEmpty {
            guard !gridCustom.contains(where: { $0.id == customCategoryID }) else { return nil }
            return customCategories.first { $0.id == customCategoryID }?.title
        }
        if let category, category != .other, !gridCategories.contains(category) { return category.title }
        return nil
    }

    private var typeGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)
        // Фон значков — цвет зоны (лицо, глаза, губы…), а не случайный по плиткам.
        let zone = ZoneTint.background(group: currentSection.group, area: currentSection.area)
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(gridCategories) { item in
                typeTile(title: item.title, icon: item.iconName, background: zone, zoneIcon: true,
                         isOn: customCategoryID.isEmpty && category == item, isFull: isFull(item)) {
                    category = item
                    customCategoryID = ""
                }
            }
            ForEach(gridCustom) { custom in
                // r14: свой значок подкатегории на его пастельной плашке (вместо папки).
                let icon = CategoryIcons.icon(for: custom.symbol)
                typeTile(title: custom.title, icon: icon.symbol, background: icon.palette.soft, ink: icon.palette.ink,
                         isOn: customCategoryID == custom.id, isFull: isFull(nil, custom: custom.id)) {
                    category = nil
                    customCategoryID = custom.id
                }
            }
            typeTile(title: ProductCategory.other.title, icon: "square.dashed", background: Color.bloomCanvas, ink: Color.bloomInk,
                     isOn: customCategoryID.isEmpty && category == .other, isFull: isFull(.other)) {
                category = .other
                customCategoryID = ""
            }
            // Своя подкатегория — на уровне типов этой зоны; создаём и сразу выбираем.
            typeTile(title: L("Своя категория"), icon: "plus", background: Color.bloomCanvas, ink: Color.bloomInk, isOn: false, isPro: !ProAccess.isPro) {
                showsNewSubcategory = true
            }
        }
        .newSubcategoryFlow(isPresented: $showsNewSubcategory, sectionKey: currentSection.id) { custom in
            category = nil
            customCategoryID = custom.id
        }
    }

    private func typeTile(title: String, icon: String, background: Color, ink: Color = ZoneTint.ink, zoneIcon: Bool = false, isOn: Bool,
                          isFull: Bool = false, isPro: Bool = false,
                          action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 8) {
                Group {
                    // r22: значки зоны — «сочнее», картинка тёмная (как r21); свои категории и «Другое» — как были.
                    if zoneIcon {
                        R20IconCircle(systemName: icon, tint: ZoneTint.tint(group: currentSection.group, area: currentSection.area), size: 40, lightJuicy: true)
                    } else {
                        TypeIcon(name: icon, size: 17)
                            .foregroundStyle(ink)
                            .frame(width: 40, height: 40)
                            .background(background, in: Circle())
                    }
                }
                .accessibilityHidden(true)
                // Две строки всегда: плитки одной высоты, длинные подписи не обрезаются.
                Text(title)
                    .font(.app(size: 13, weight: isOn ? .semibold : .medium))
                    .foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, minHeight: 34, maxHeight: 34, alignment: .top)
            }
            .padding(.horizontal, 6)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 104, alignment: .top)
            .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(isOn ? Color.bloomInk : .clear, lineWidth: 1.5)
            }
            .overlay(alignment: .topTrailing) {
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.bloomOnInk)
                        .frame(width: 20, height: 20)
                        .background(Color.bloomInk, in: Circle())
                        .padding(8)
                } else if isPro {
                    ProTag().padding(8)
                }
            }
            .opacity(isFull ? 0.4 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isFull)
        .accessibilityLabel(isPro ? L("\(title), функция Pro") : title)
        .accessibilityValue(isFull ? L("Уже \(Lifecycle.freeLimit) средств") : "")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Сканера нет — честно предлагаем сфотографировать этикетку: фото сохранится в карточке.
    /// QA M5: строка открывает камеру; справа — отдельная кнопка галереи. Без камеры — понятное сообщение.
    private var scanRow: some View {
        HStack(spacing: 8) {
            Button {
                if ProductPhoto.isCameraAvailable { showsCamera = true } else { showsNoCamera = true }
            } label: {
                HStack(spacing: 14) {
                    photoSquare(size: 44, radius: 14)
                    Text(photoData == nil ? L("Сфотографировать упаковку") : L("Фото упаковки добавлено"))
                        .font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { showsLibrary = true } label: {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 44, height: 44)
                    .background(Color.bloomCanvas, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Выбрать из галереи"))
        }
        .padding(14)
        .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.top, 4)
    }

    // MARK: - Шаг 2

    // r19: второй шаг — разделы, как в карточке (Главное · Сроки · Покупка), переключатель-пилюли
    // и свайп вместо одного длинного скролла. «Сохранить» видна всегда: внизу, а пока открыта клавиатура — в шапке.
    private var stepTwo: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                topBar(leading: "chevron.left", leadingLabel: startedQuick ? L("Назад") : L("Назад к типу")) {
                    if startedQuick { goTo(step: 0) } else { typeReturnStep = 2; goTo(step: 1) }
                } trailing: {
                    if focus != nil {
                        Button(action: save) {
                            Text(L("Сохранить"))
                                .font(.app(size: 15, weight: .semibold))
                                .foregroundStyle(Color.bloomOnAction)
                                .padding(.horizontal, 16)
                                .frame(height: 40)
                                .background(Color.bloomAction, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(trimmedName.isEmpty)
                        .opacity(trimmedName.isEmpty ? 0.3 : 1)
                    } else {
                        Color.clear.frame(width: 44, height: 44)
                    }
                }
                // QA X4: пока вводят бренд, заголовок и разделы уходят — подсказкам нужно место над клавиатурой.
                if focus != .brand {
                    // Заголовок — вопрос раздела (решение основательницы по r19).
                    BloomTitle(title: sectionTitle)
                        .animation(.snappy, value: addSection)
                    PillSectionBar(options: addSections.map { ($0, $0.title) }, selection: $addSection)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)

            TabView(selection: $addSection) {
                addPage { mainPage }.tag(AddSection.main)
                if !isBrush { addPage { datesPage }.tag(AddSection.dates) }
                addPage { purchasePage }.tag(AddSection.purchase)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.snappy, value: addSection)
        }
        .sheet(isPresented: $showsShadePicker) {
            ShadePickerSheet(shade: $shade, shadeHex: $shadeHex)
        }
        .safeAreaInset(edge: .bottom) {
            // Пока открыта клавиатура, «Сохранить» — в шапке, чтобы не закрывать подсказки брендов (BUG-03).
            if focus == nil {
                bottomAction(title: L("Сохранить на полку"), showsArrow: false,
                             isEnabled: !trimmedName.isEmpty, hint: L("Введите название"), action: save)
            }
        }
    }

    private var isBrush: Bool { customCategoryID.isEmpty && category?.isBrush == true }
    /// У кисти нет «Сроков»: статус стоит в «Главном».
    private var addSections: [AddSection] { isBrush ? [.main, .purchase] : AddSection.allCases }

    private var sectionTitle: String {
        switch addSection {
        case .main: L("Как называется?")
        case .dates: L("Когда открыли?")
        case .purchase: isBrandGift ? L("Откуда подарок?") : L("Где купили?")
        }
    }

    private func addPage<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let page = content()
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { page }
                    .padding(.horizontal, 24)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            // QA X4: поле бренда — к верху, подсказки под ним над клавиатурой.
            .onChange(of: focus) { _, field in
                guard field == .brand else { return }
                withAnimation(.snappy) { proxy.scrollTo("brand-field", anchor: .top) }
            }
            .onChange(of: brand) { _, _ in
                guard focus == .brand else { return }
                proxy.scrollTo("brand-field", anchor: .top)
            }
        }
    }

    // Главное: фото и тип, название, бренд, оттенок.
    @ViewBuilder private var mainPage: some View {
        HStack(spacing: 12) {
            Button { focus = nil; showsPhotoChoice = true } label: {
                photoSquare(size: 52, radius: 20).frame(width: 52, height: 52)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(photoData == nil ? L("Добавить фото") : L("Изменить фото"))
            typeChip
        }
        fieldLabel(L("Название")).padding(.top, 2)
        bloomTextField(L("Например, Noni Energy Ampoule"), text: $name, field: .name)
            .submitLabel(.next)
            .onSubmit { focus = .brand }
        fieldLabel(L("Бренд")).padding(.top, 4)
            .id("brand-field")
        VStack(spacing: 8) {
            bloomTextField(L("Начните вводить"), text: $brand, field: .brand)
                .submitLabel(.done)
                .onSubmit { confirmedBrand = brand; focus = nil }
            if showsBrandSuggestions {
                brandSuggestions()
            } else if !favoriteBrands.isEmpty {
                favoriteBrandChips
            }
        }
        if isBrush {
            fieldLabel(L("Статус")).padding(.top, 4)
            BloomSegmented(options: [(ProductState.closed, L("Новое")), (.open, L("Пользуюсь"))], selection: $state)
        }
        if isMakeupSelection, !isBrush {
            ShadeRow(shade: shade, shadeHex: shadeHex, placeholder: L("Необязательно"), titleSize: 17) {
                focus = nil
                showsShadePicker = true
            }
            .padding(.horizontal, 16)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.top, 4)
        }
        // Значки, «Где лежит» и комментарий — в конце «Главного» (3 раздела вместо 4).
        notesPage.padding(.top, 6)
    }

    // Сроки: статус, срок после вскрытия, вскрыто, годен до.
    private var permanentTitle: String {
        category?.group == .makeup ? L("Ежедневный макияж") : ProductState.permanentCare.title
    }

    @ViewBuilder private var datesPage: some View {
        fieldLabel(L("Статус"))
        FlowChips(spacing: 8) {
            ForEach([ProductState.closed, .open, .testing, .permanentCare, .awaitingTesting]) { item in
                BloomChip(title: item == .permanentCare ? permanentTitle : item.title, isOn: state == item) {
                    // Неудобство 6 (run 8): «Постоянный уход» на невскрытом — как значок, с вопросом.
                    if item == .permanentCare, state != .permanentCare, openingDate == nil {
                        askPermanentOpen = true
                    } else {
                        withAnimation(.snappy) { state = item }
                    }
                }
            }
        }
        .alert(L("Открыть сегодня?"), isPresented: $askPermanentOpen) {
            Button(L("Открыть сегодня")) {
                withAnimation(.snappy) { state = .permanentCare; openingDate = .now }
            }
            Button(L("Не вскрывать")) { withAnimation(.snappy) { state = .permanentCare } }
            Button(L("Не сейчас"), role: .cancel) {}
        } message: {
            Text(L("«\(permanentTitle)» можно отметить и у невскрытого средства."))
        }

        fieldLabel(L("Срок после вскрытия")).padding(.top, 4)
        // QA run 8, B5: чипы переносятся на вторую строку — выбранное «Не знаю» и «Другое…» видны сразу.
        FlowChips(spacing: 8) {
                // QA неудобство 3: «3 мес» — для туши; остальное — «Другое…» (дубль-степпер убран).
                ForEach([3, 6, 12, 24], id: \.self) { months in
                    BloomChip(title: L("\(months) мес"), isOn: paoMonths == months) { paoMonths = months }
                }
                BloomChip(title: L("Не знаю"), isOn: paoMonths == 0) { paoMonths = 0 }
                Menu {
                    Picker(L("Срок после вскрытия"), selection: $paoMonths) {
                        ForEach([1, 2, 4, 9, 18, 30, 36], id: \.self) { Text(L("\($0) мес")).tag($0) }
                    }
                } label: {
                    let custom = ![0, 3, 6, 12, 24].contains(paoMonths)
                    Text(custom ? L("\(paoMonths) мес") : L("Другое…"))
                        .font(.app(size: 15, weight: custom ? .semibold : .regular))
                        .foregroundStyle(custom ? Color.bloomOnInk : Color.bloomInk)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(custom ? Color.bloomInk : Color.bloomCard, in: Capsule())
                        .overlay(Capsule().strokeBorder(custom ? Color.clear : Color.bloomCardLine, lineWidth: 1))
                }
                .accessibilityLabel(L("Другой срок после вскрытия"))
        }
        Text(L("Значок открытой баночки на упаковке, например 12M"))
            .font(.app(size: 13))
            .foregroundStyle(Color.bloomMuted)
            .padding(.leading, 4)
            .padding(.top, -4)
        datesCard
        if let warning = Lifecycle.openingBeforePurchaseWarning(opening: openingDate, purchase: purchaseDate) {
            SoftDateWarning(text: warning).padding(.horizontal, 4)
        }
    }

    // Покупка: откуда, дата покупки (лист с календарём), цена с валютой, магазин, объём.
    @ViewBuilder private var purchasePage: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text(L("Откуда")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                SourceSegmented(isGift: $isBrandGift).frame(width: 190)
            }
            .frame(minHeight: 58)
            Divider().overlay(Color.bloomLine)
            HStack(spacing: 10) {
                Text(isBrandGift ? L("Дата получения") : L("Дата покупки"))
                    .font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                Button { showsPurchaseDate = true } label: {
                    Text(purchaseDate.map { BloomFormat.dayMonthShortYear($0) } ?? L("Выбрать дату"))
                        .font(.app(size: 15, weight: purchaseDate == nil ? .semibold : .regular))
                        .foregroundStyle(Color.bloomInk)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 34)
                        .background(Color.bloomCanvas, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isBrandGift ? L("Дата получения") : L("Дата покупки"))
                if purchaseDate != nil {
                    Button { withAnimation(.snappy) { purchaseDate = nil } } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.bloomMuted)
                            .frame(width: 28, height: 28)
                            .background(Color.bloomCanvas, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Убрать дату"))
                }
            }
            .frame(minHeight: 54)
            if let warning = Lifecycle.openingBeforePurchaseWarning(opening: openingDate, purchase: purchaseDate) {
                SoftDateWarning(text: warning).padding(.bottom, 10)
            }
            // 20.12: получения от брендов убраны из интерфейса — у подарка только источник «Подарок».
            if !isBrandGift {
                Divider().overlay(Color.bloomLine)
                HStack(spacing: 10) {
                    Text(L("Цена")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    TextField("", text: $priceText, prompt: focus == .price ? nil : Text(L("только для вас")).foregroundStyle(Color.bloomMuted))
                        .keyboardType(.decimalPad)
                        .font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                        .multilineTextAlignment(.trailing)
                        .focused($focus, equals: .price)
                        .accessibilityLabel(L("Цена"))
                    Menu {
                        Picker(L("Валюта"), selection: $currencyCode) {
                            ForEach(Lifecycle.currencyOptions(including: currencyCode), id: \.code) { Text($0.title).tag($0.code) }
                        }
                    } label: {
                        unitCapsule(Lifecycle.symbol(for: currencyCode))
                    }
                    .accessibilityLabel(L("Валюта: \(Lifecycle.symbol(for: currencyCode))"))
                }
                .frame(minHeight: 54)
                Divider().overlay(Color.bloomLine)
                HStack(spacing: 12) {
                    Text(L("Магазин")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    TextField("", text: $shop, prompt: focus == .shop ? nil : Text(L("где купили")).foregroundStyle(Color.bloomMuted))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                        .multilineTextAlignment(.trailing)
                        .focused($focus, equals: .shop)
                        .submitLabel(.done)
                        .onSubmit { focus = nil }
                        .accessibilityLabel(L("Магазин"))
                }
                .frame(minHeight: 54)
            }
            if !isBrush {
            Divider().overlay(Color.bloomLine)
            HStack(spacing: 10) {
                Text(L("Объём")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                TextField("", text: $volumeText, prompt: focus == .volume ? nil : Text(L("не указан")).foregroundStyle(Color.bloomMuted))
                    .keyboardType(.decimalPad)
                    .font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.trailing)
                    .focused($focus, equals: .volume)
                    .accessibilityLabel(L("Объём"))
                Menu {
                    Picker(L("Единица"), selection: $volumeUnit) {
                        ForEach(VolumeUnit.allCases) { Text(LD($0.rawValue)).tag($0.rawValue) }
                    }
                } label: {
                    unitCapsule(LD(volumeUnit))
                }
                .accessibilityLabel(L("Единица объёма: \(LD(volumeUnit))"))
            }
            .frame(minHeight: 54)
            }
        }
        .padding(.horizontal, 18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        Text(isBrandGift ? L("У подарка цены и магазина нет. Их можно добавить позже, если купите сами.")
                         : L("Цена видна только вам и попадает в статистику трат."))
            .font(.app(size: 13))
            .foregroundStyle(Color.bloomMuted)
            .padding(.horizontal, 4)
    }

    private func unitCapsule(_ title: String) -> some View {
        HStack(spacing: 3) {
            Text(title).font(.app(size: 15, weight: .semibold))
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).accessibilityHidden(true)
        }
        .foregroundStyle(Color.bloomInk)
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(Color.bloomCanvas, in: Capsule())
    }

    // Конец «Главного»: значки, где лежит, комментарий.
    @ViewBuilder private var notesPage: some View {
        fieldLabel(L("Значки"))
        FlowChips(spacing: 8) {
            BadgeToggleChip(title: L("Любимое"), icon: "heart.fill", ink: Color.heartOn, isOn: $isFavorite)
            BadgeToggleChip(title: L("Сделать обзор"), icon: "video.fill", ink: Color(hex: 0x4A6FD8), isOn: $needsReview)
            BadgeToggleChip(title: L("Не понравилось"), icon: "hand.thumbsdown.fill", ink: Color(hex: 0x6E6A78), isOn: $isDisliked)
        }
        fieldLabel(L("Где лежит")).padding(.top, 6)
        bloomPlainCardField(L("Например, ванная · верхняя полка"), text: $storageLocation, field: .storage)
        fieldLabel(L("Комментарий")).padding(.top, 4)
        TextField("", text: $comment,
                  prompt: Text(L("Можно добавить в любой момент")).foregroundStyle(Color.bloomMuted),
                  axis: .vertical)
            .lineLimit(4...8)
            .focused($focus, equals: .comment)
            .font(.app(size: 15))
            .foregroundStyle(Color.bloomInk)
            .padding(16)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func bloomPlainCardField(_ prompt: String, text: Binding<String>, field: Field) -> some View {
        TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color.bloomMuted))
            .font(.app(size: 15))
            .foregroundStyle(Color.bloomInk)
            .focused($focus, equals: field)
            .submitLabel(.done)
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var typeChip: some View {
        Button { typeReturnStep = 2; goTo(step: 1) } label: {
            HStack(spacing: 12) {
                selectedTypeIcon
                // QA X15: длинный тип («Тональное средство · лицо») — в две строки, не обрезаем.
                Text(selectedTypeTitle)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                Text(hasSelection ? L("Изменить") : L("Выбрать"))
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity, minHeight: 52)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Тип: \(selectedTypeTitle). Изменить"))
    }

    @ViewBuilder private var selectedTypeIcon: some View {
        if customCategoryID.isEmpty {
            R20IconCircle(systemName: selectedIcon,
                          tint: ZoneTint.tint(group: category?.group ?? currentSection.group,
                                              area: category?.area ?? currentSection.area), size: 40, lightJuicy: true)
        } else {
            Image(systemName: selectedIcon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(ZoneTint.ink)
                .frame(width: 40, height: 40)
                .background(selectedZoneColor, in: Circle())
        }
    }

    /// «Сыворотка · Уход, лицо»: тип и его зона.
    private static func typeTitle(for category: ProductCategory) -> String {
        var parts = [category.title]
        // QA X3/X16: «Сыворотка · брови и ресницы», «Масло · уход за губами» — уход не путается с макияжем.
        if let area = category.area { parts.append(ShelfSection(group: category.group, area: area).inlineTitle) }
        return parts.joined(separator: " · ")
    }

    /// Быстрый экран, как в макете: «Сыворотка · Уход, лицо».
    private static func quickTypeTitle(for category: ProductCategory) -> String {
        let group = category.group == .makeup ? L("Косметичка") : L("Уход")
        guard let area = category.area else { return "\(category.title) · \(group)" }
        return "\(category.title) · \(group), \(area.inlineTitle)"
    }

    /// Оттенок предлагаем для косметички: тип макияжа или своя подкатегория в разделе макияжа.
    private var isMakeupSelection: Bool {
        if let custom = customCategories.first(where: { $0.id == customCategoryID }) {
            return custom.sectionKey.hasPrefix(BeautyGroup.makeup.rawValue)
        }
        if let category { return category.group == .makeup }
        return kind == .makeup
    }

    private var hasSelection: Bool { category != nil || !customCategoryID.isEmpty }

    private var selectedZoneColor: Color {
        if let category, let area = category.area { return ZoneTint.background(group: category.group, area: area) }
        return ZoneTint.background(group: currentSection.group, area: currentSection.area)
    }

    private var selectedIcon: String {
        if !customCategoryID.isEmpty {
            return CategoryIcons.icon(for: customCategories.first { $0.id == customCategoryID }?.symbol ?? "").symbol
        }
        return category?.iconName ?? "square.grid.2x2"
    }

    private var selectedTypeTitle: String {
        if let custom = customCategories.first(where: { $0.id == customCategoryID }) { return custom.title }
        if let category { return Self.typeTitle(for: category) }
        return L("Тип не выбран")
    }

    // MARK: Бренд с подсказками

    private var trimmedBrand: String { brand.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// QA X4: подсказки не пропадают, если клавиатуру убрали, — пока бренд не выбран.
    private var showsBrandSuggestions: Bool {
        !trimmedBrand.isEmpty && brand != confirmedBrand
    }

    private var matchingBrands: [Brand] {
        let query = Brand.key(for: trimmedBrand)
        guard !query.isEmpty else { return [] }
        // 20.12: по вхождению, но с начала выше; русские названия и транслит (BrandSearch).
        return BrandSearch.ranked(brands, query: trimmedBrand,
                                  isMine: { $0.isFavorite || productCount(for: $0) > 0 }, limit: 8).map(\.brand)
    }

    private func productCount(for brand: Brand) -> Int {
        products.reduce(0) { $0 + (Brand.key(for: $1.brand) == brand.key ? 1 : 0) }
    }

    private var favoriteBrands: [Brand] {
        brands.filter(\.isFavorite)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Любимые бренды — быстрый выбор под полем.
    private var favoriteBrandChips: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill").accessibilityHidden(true).font(.system(size: 10, weight: .semibold))
                Text(L("Любимые")).font(.app(size: 13, weight: .medium))
            }
            .foregroundStyle(Color.bloomMuted)
            .padding(.leading, 4)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(favoriteBrands) { item in
                        BloomChip(title: item.name, isOn: Brand.key(for: brand) == item.key) {
                            brand = item.name
                            confirmedBrand = item.name
                            focus = nil
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                    }
                }
                .padding(.horizontal, 24)
            }
            .padding(.horizontal, -24)
            .scrollIndicators(.hidden)
        }
        .padding(.top, 2)
    }

    /// `addsOwn: false` — без строки «Добавить свой бренд»: на быстром экране она закреплена над клавиатурой.
    private func brandSuggestions(addsOwn: Bool = true) -> some View {
        let hits = matchingBrands
        let showsAdd = addsOwn && canAddOwnBrand
        return VStack(spacing: 0) {
            ForEach(Array(hits.enumerated()), id: \.element.key) { index, item in
                Button {
                    brand = item.name
                    confirmedBrand = item.name
                    focus = nil
                } label: {
                    HStack {
                        highlighted(item.name)
                        Spacer(minLength: 8)
                        let count = productCount(for: item)
                        if count > 0 {
                            Text("\(count)")
                                .font(.app(size: 15))
                                .foregroundStyle(Color.bloomMuted)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < hits.count - 1 || showsAdd { Divider().overlay(Color.bloomLine) }
            }
            if showsAdd { addOwnBrandRow }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// В справочнике нет бренда точно с таким названием: можно добавить свой.
    private var canAddOwnBrand: Bool {
        !matchingBrands.contains { $0.key == Brand.key(for: trimmedBrand) }
    }

    private var addOwnBrandRow: some View {
        Button {
            confirmedBrand = brand
            focus = nil
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus").accessibilityHidden(true).font(.system(size: 14, weight: .semibold))
                Text(L("Добавить свой бренд «\(trimmedBrand)»"))
                    .font(.app(size: 15, weight: .semibold))
                    .lineLimit(1)
                Spacer()
            }
            .foregroundStyle(Color.bloomInk)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Совпадение с запросом — жирным, как в макете.
    private func highlighted(_ title: String) -> Text {
        let query = trimmedBrand
        guard let range = title.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) else {
            return Text(title).font(.app(size: 17)).foregroundColor(Color.bloomInk)
        }
        return Text(title[..<range.lowerBound]).font(.app(size: 17)).foregroundColor(Color.bloomInk)
            + Text(title[range]).font(.app(size: 17, weight: .semibold)).foregroundColor(Color.bloomInk)
            + Text(title[range.upperBound...]).font(.app(size: 17)).foregroundColor(Color.bloomInk)
    }

    // MARK: Даты

    private var datesCard: some View {
        VStack(spacing: 0) {
            dateRow(.opened, title: L("Вскрыто"), subtitle: openedSubtitle)
            if editingDate == .opened {
                dateEditor(date: $openingDate, clearTitle: L("Не вскрыто"))
            }
            Divider().overlay(Color.bloomLine)
            dateRow(.expiry, title: L("Годен до"), subtitle: expirySubtitle)
            if editingDate == .expiry {
                dateEditor(date: $expiryDate, clearTitle: L("Не указывать"))
            }
        }
        .padding(.horizontal, 16)
        .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var openedSubtitle: String {
        guard let openingDate else { return L("Не вскрыто") }
        let date = BloomFormat.dayMonth(openingDate)
        return Calendar.current.isDateInToday(openingDate) ? L("сегодня, \(date)") : date
    }

    private var expirySubtitle: String {
        guard let expiryDate else { return L("Необязательно") }
        let f = AppLocale.dateFormatter(ru: "d MMM yyyy", template: "dMMMyyyy")
        return f.string(from: expiryDate)
    }

    private func dateRow(_ row: DateRow, title: String, subtitle: String) -> some View {
        Button {
            withAnimation(.snappy) {
                if editingDate == row {
                    editingDate = nil
                } else {
                    // Только раскрываем: дату ставит выбор в календаре или «Сегодня» в нём (BUG-14).
                    editingDate = row
                }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text(subtitle).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomChevron)
                    .rotationEffect(.degrees(editingDate == row ? 90 : 0))
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// QA run 8, B6: как в карточке — капсула «Выбрать дату», в календаре есть «Сегодня».
    private func dateEditor(date: Binding<Date?>, clearTitle: String) -> some View {
        HStack {
            BloomCompactDatePicker(title: editingDate == .opened ? L("Дата вскрытия") : L("Годен до"),
                                   selection: Binding(get: { date.wrappedValue ?? (editingDate == .opened ? .now : (Calendar.current.date(byAdding: .year, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? .now)) }, set: { date.wrappedValue = $0 }),
                                   upTo: editingDate == .opened ? .now : nil,
                                   emptyTitle: date.wrappedValue == nil ? L("Выбрать дату") : nil,
                                   requiresPick: editingDate == .expiry && date.wrappedValue == nil)
            Spacer()
            if date.wrappedValue != nil {
            Button {
                withAnimation(.snappy) {
                    date.wrappedValue = nil
                    editingDate = nil
                }
            } label: {
                Text(clearTitle)
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Color.bloomCanvas, in: Capsule())
            }
            .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 12)
    }

    private func topBar<Trailing: View>(leading: String, leadingLabel: String, leadingAction: @escaping () -> Void,
                                        @ViewBuilder trailing: () -> Trailing) -> some View {
        // r32: полоски «Шаг N из 3» нет — сохранить можно сразу с первого экрана, остальные шаги необязательны.
        HStack {
            RoundIconButton(systemName: leading, label: leadingLabel, action: leadingAction)
            Spacer()
            trailing()
        }
        .padding(.top, 8)
    }

    private func bottomAction(title: String, showsArrow: Bool, isEnabled: Bool, hint: String,
                              action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            Button(action: action) {
                HStack(spacing: 10) {
                    Text(title)
                    if showsArrow { Image(systemName: "arrow.right").accessibilityHidden(true).font(.system(size: 15, weight: .bold)) }
                }
            }
            .buttonStyle(BloomPrimaryButtonStyle())
            .disabled(!isEnabled)
            if !isEnabled {
                Text(hint)
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.bloomCanvas.ignoresSafeArea(edges: .bottom))
    }

    /// Квадрат фото: фото пользователя или шейдер «Два пятна» с камерой.
    @ViewBuilder
    private func photoSquare(size: CGFloat, radius: CGFloat) -> some View {
        if let photoData, let image = UIImage(data: photoData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            ZStack {
                Color.bloomCard
                Image(systemName: "camera")
                    .font(.system(size: size * 0.32, weight: .regular))
                    .foregroundStyle(Color.bloomMuted)
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
        }
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(.app(size: 13, weight: .medium))
            .foregroundStyle(Color.bloomMuted)
    }

    private func smallLabel(_ title: String) -> some View {
        Text(title)
            .font(.app(size: 13, weight: .medium))
            .foregroundStyle(Color.bloomMuted)
    }

    private func bloomTextField(_ prompt: String, text: Binding<String>, field: Field) -> some View {
        TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color(hex: 0xA7A3B3)))
            .font(.app(size: 17))
            .foregroundStyle(Color.bloomInk)
            .focused($focus, equals: field)
            .accessibilityLabel(field == .brand ? L("Бренд") : L("Название"))
            .autocorrectionDisabled(field == .brand)
            .textInputAutocapitalization(field == .brand ? .never : .sentences)
            .padding(.leading, 18)
            .padding(.trailing, focus == field ? 84 : 18)
            // «Готово» прямо в поле, пока оно в фокусе: над клавиатурой оно закрывало бы подсказки брендов.
            .overlay(alignment: .trailing) {
                if focus == field {
                    Button { focus = nil } label: {
                        Text(L("Готово")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 4)
                }
            }
            .frame(minHeight: 56)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(focus == field ? Color.bloomInk : .clear, lineWidth: 1.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func plainField(_ prompt: String, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color.bloomMuted))
            .font(.app(size: 15))
            .submitLabel(.done)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Color.bloomCanvas, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func close() {
        focus = nil
        if isDirty { showsDiscard = true } else { dismiss() }
    }

    private func goTo(step newStep: Int) {
        focus = nil
        withAnimation(.snappy) { step = newStep }
    }

    /// Если пришла своя категория — раскрыть её раздел на первом шаге.
    private func syncSectionFromCustomCategory() {
        guard !customCategoryID.isEmpty,
              let custom = customCategories.first(where: { $0.id == customCategoryID }),
              let section = TaxonomyCatalog.sections.first(where: { $0.id == custom.sectionKey }) else { return }
        area = section.area
        kind = section.group == .makeup ? .makeup : .care
    }

    /// Без Pro: типы, где уже 5 средств. Выбрать их нельзя, поэтому и вводить впустую нечего.
    private var fullKeys: Set<String> { Lifecycle.fullKeys(products) }

    private func isFull(_ category: ProductCategory?, custom: String = "") -> Bool {
        fullKeys.contains(Lifecycle.limitKey(category: category, customCategoryID: custom, section: currentSection.id))
    }

    private var limitKey: String { Lifecycle.limitKey(category: category, customCategoryID: customCategoryID, section: currentSection.id) }

    private var limitTypeTitle: String {
        customCategories.first { $0.id == customCategoryID }?.title ?? category?.title ?? L("Средство")
    }

    private func save() {
        let cleanedName = trimmedName
        guard !cleanedName.isEmpty else { return }
        guard Lifecycle.canAdd(key: limitKey, context: modelContext) else {
            focus = nil
            showsLimit = true
            return
        }
        let cleanedBrand = trimmedBrand
        let product = Product(name: cleanedName, brand: cleanedBrand)
        product.category = category ?? .other
        product.customCategoryID = customCategoryID
        product.reminderAnchorAt = .now
        if category == .other, customCategoryID.isEmpty { product.otherSectionKey = currentSection.id }
        product.hasCategory = category != nil || !customCategoryID.isEmpty
        product.changeState(to: state)
        product.storageLocation = storageLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        product.reviewText = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        product.purchaseDate = purchaseDate
        product.openingDate = openingDate
        product.expiryDate = expiryDate
        product.paoMonths = paoMonths
        product.isFavorite = isFavorite
        product.isBrandGift = isBrandGift
        product.needsReview = needsReview
        product.isDisliked = isDisliked
        product.source = isBrandGift ? .brandPR : .bought
        product.photoData = photoData
        product.volumeValue = ProductDetailView.number(volumeText)
        product.volumeUnit = volumeUnit
        if !isBrandGift {
            product.price = ProductDetailView.number(priceText)
            if product.price != nil { product.currencyCode = currencyCode }
            product.shop = shop.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if product.isBrush {
            // Введённое до выбора типа «Кисти» не сохраняем: у кисти этих полей нет.
            product.expiryDate = nil
            product.paoMonths = 0
            product.volumeValue = nil
        }
        if isMakeupSelection, !product.isBrush {
            product.shade = shade.trimmingCharacters(in: .whitespacesAndNewlines)
            product.shadeHex = shadeHex
        }
        if !cleanedBrand.isEmpty {
            var brandsByKey = Dictionary(uniqueKeysWithValues: brands.map { ($0.key, $0) })
            AppBootstrap.ensureBrand(cleanedBrand, isCustom: true, context: modelContext, brands: &brandsByKey)
        }
        // r38: первое активное средство в категории, где активных ещё не было, — Спун на Главной удивлён.
        // На пустой полке (самое первое средство) не показываем.
        let activeBefore = products.filter { $0.state.isActive }
        let opensCategory = product.state.isActive && !activeBefore.isEmpty
            && !activeBefore.contains { $0.limitKey == product.limitKey }
        modelContext.insert(product)
        try? modelContext.save()
        if opensCategory { SpoonMoments.shared.celebrate(.oh) }
        ExpiryReminders.shared.scheduleSoon(context: modelContext)
        // Есть срок, а уведомления ещё не разрешали — Спун спросит, когда форма закроется.
        if product.effectiveExpiry != nil { ReminderPermissionPrompt.shared.offerIfNeeded() }
        dismiss()
        // Считаем только полку: в тексте «10 средств на полке», архив сюда не входит.
        if product.isOnShelf { CelebrationCenter.shared.shelfGrew(to: activeBefore.count + 1) }
    }
}

/// Своё подтверждение вместо системного алерта: «Не сохранять?» (BUG-15).
struct DiscardConfirmSheet: View {
    var onDiscard: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Не сохранять?")).font(.display(size: 26)).foregroundStyle(Color.bloomInk)
                .padding(.top, 24)
            Text(L("Введённое пропадёт.")).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
            Spacer(minLength: 8)
            Button(L("Продолжить заполнять")) { dismiss() }
                .buttonStyle(BloomPrimaryButtonStyle())
            Button {
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onDiscard() }
            } label: {
                Text(L("Не сохранять")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomExpText)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(BloomBackground())
        .presentationDetents([.height(270)])
        .presentationCornerRadius(32)
    }
}
