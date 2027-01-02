import Foundation
import SwiftData
import SwiftUI

// Жизненный цикл средства: «Закончилось» → «Обновить» → «Купила снова» (или в архив),
// история упаковок, «Сколько осталось», объём, цена и лимит бесплатной версии.

/// Одна прошлая упаковка: когда начала и когда закончила.
struct PackRecord: Codable, Hashable {
    var number: Int
    var start: Date
    var end: Date
    /// true — выбросила, а не допользовала.
    var discarded: Bool = false
    /// Цена этой упаковки, её валюта и дата покупки (1.2 (15)). У старых записей — nil.
    var price: Double? = nil
    var currencyCode: String? = nil
    var purchaseDate: Date? = nil
    /// Эта упаковка была подарком (R19-2). У старых записей nil: считаем покупкой.
    var isGift: Bool? = nil

    /// «2 390 ₽» или nil, если цену этой упаковки не указали.
    var priceText: String? {
        guard let price, price > 0 else { return nil }
        let code = (currencyCode?.isEmpty == false ? currencyCode! : Lifecycle.defaultCurrency)
        return Lifecycle.money(price, code: code)
    }

    var days: Int {
        let calendar = Calendar.current
        return max(calendar.dateComponents([.day], from: calendar.startOfDay(for: start),
                                           to: calendar.startOfDay(for: end)).day ?? 0, 0)
    }
}

enum VolumeUnit: String, CaseIterable, Identifiable {
    case ml = "мл"
    case g = "г"
    case pcs = "шт"
    var id: String { rawValue }
}

extension Product {
    var packHistory: [PackRecord] {
        get {
            guard let packHistoryData else { return [] }
            return (try? JSONDecoder().decode([PackRecord].self, from: packHistoryData)) ?? []
        }
        set { packHistoryData = try? JSONEncoder().encode(newValue) }
    }

    /// Начало текущей упаковки: вскрытие, покупка или создание карточки.
    var currentPackStart: Date { openingDate ?? purchaseDate ?? renewedAt ?? createdAt }

    /// Сколько дней идёт текущая упаковка: от её вскрытия или покупки до сегодня (0 — с сегодняшнего дня).
    func currentPackDays(now: Date = .now) -> Int {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: currentPackStart),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        return max(days, 0)
    }

    /// Подпись в строке «Упаковки»: «сейчас 2-я · сегодня» / «сейчас 2-я · 5 дн»; не на полке — «было 3».
    func packSummary(now: Date = .now) -> String {
        guard isOnShelf else { return L("было \(packCount)") }
        let days = currentPackDays(now: now)
        return days == 0 ? L("сейчас \(packCount)-я · сегодня") : L("сейчас \(packCount)-я · \(days) дн")
    }

    /// Сколько в среднем хватает упаковки (только допользованные), nil — ещё не было.
    var averagePackDays: Int? {
        // Упаковка, которой хватило меньше дня (ошибка или пробник), средний срок не тянет (QA run 10, B6).
        let finished = packHistory.filter { !$0.discarded && $0.days >= 1 }
        guard !finished.isEmpty else { return nil }
        return finished.map(\.days).reduce(0, +) / finished.count
    }

    private func closeCurrentPack(discarded: Bool, at date: Date) {
        var history = packHistory
        // «Закончилось», потом «Выбросить»: упаковка уже записана и остаётся в «До дна» (решение 30.12).
        if history.contains(where: { $0.number == packCount }) { return }
        // Цена, валюта и дата покупки уходят в историю вместе с упаковкой.
        history.append(PackRecord(number: packCount, start: currentPackStart, end: date, discarded: discarded,
                                  price: price, currencyCode: currencyCode.isEmpty ? nil : currencyCode,
                                  purchaseDate: purchaseDate, isGift: isBrandGift))
        packHistory = history
    }

    /// Одна покупка для статистики трат: упаковка, её цена, валюта и день покупки.
    struct Purchase: Equatable {
        var date: Date
        var price: Double
        var currencyCode: String
        var isGift: Bool
    }

    /// Все покупки этой карточки: прошлые упаковки из истории (с ценой) и текущая упаковка.
    /// Текущая упаковка считается по полям карточки, если её ещё нет в истории с ценой — без двойного счёта.
    var purchases: [Purchase] {
        let fallbackCode = Lifecycle.defaultCurrency
        var result: [Purchase] = []
        var currentCounted = false
        for record in packHistory {
            guard let p = record.price, p > 0 else { continue }
            if record.number == packCount { currentCounted = true }
            result.append(Purchase(date: record.purchaseDate ?? record.start, price: p,
                                   currencyCode: record.currencyCode ?? fallbackCode,
                                   // Признак на карточке относится только к текущей упаковке.
                                   isGift: record.number == packCount ? isBrandGift : (record.isGift ?? false)))
        }
        if !currentCounted, let p = price, p > 0 {
            result.append(Purchase(date: purchaseDate ?? renewedAt ?? createdAt, price: p,
                                   currencyCode: currencyCode.isEmpty ? fallbackCode : currencyCode, isGift: isBrandGift))
        }
        return result
    }

    /// Запомнить, каким средство было на полке, — для «Вернуть на полку».
    private func rememberShelfState() {
        guard isOnShelf else { return }
        stateBeforeFinish = state.rawValue
        remainingBeforeFinish = remainingPercent
    }

    /// Выбросила (а не допользовала): по дате или по последней записи упаковки.
    var wasDiscarded: Bool {
        guard !isOnShelf else { return false }
        if discardedAt != nil { return true }
        return packHistory.first(where: { $0.number == packCount })?.discarded == true
    }

    /// «Вернуть на полку» доступно у закончившегося, выброшенного и архивного.
    var canReturnToShelf: Bool { !isOnShelf && !state.isActive }

    /// «Вернуть на полку» (20.12): отмена окончания — прежний статус, даты и та же упаковка.
    /// Запись упаковки, закрытой окончанием, убирается (откатывает «до дна» и статистику).
    /// Название, тип и бренд не меняются — это не «Купила снова» и не новая карточка.
    func returnToShelf() {
        guard canReturnToShelf else { return }
        var history = packHistory
        if let i = history.lastIndex(where: { $0.number == packCount }) {
            history.remove(at: i)
            packHistory = history
        }
        if let saved = ProductState(rawValue: stateBeforeFinish), saved.isActive {
            state = saved
        } else {
            // Старые данные без сохранённого статуса: «Открыто» с прежней датой вскрытия.
            state = openingDate != nil ? .open : .closed
        }
        // Старые данные без сохранённого остатка — остаток не трогаем (не 100 %).
        remainingPercent = remainingBeforeFinish ?? remainingPercent
        finishedAt = nil
        discardedAt = nil
        stateBeforeFinish = ""
        remainingBeforeFinish = nil
    }

    /// «Закончилось»: в «Обновить», упаковка уходит в историю.
    func markFinished(at date: Date = .now) {
        rememberShelfState()
        closeCurrentPack(discarded: false, at: date)
        state = .refill
        finishedAt = date
        remainingPercent = 0
    }

    /// «Выбросила»: сразу в архив, без вопросов.
    func markDiscarded(at date: Date = .now) {
        rememberShelfState()
        closeCurrentPack(discarded: true, at: date)
        state = .archived
        // Уже закончилось раньше — дату окончания не перезаписываем (QA run 10, B7).
        if finishedAt == nil { finishedAt = date }
        discardedAt = date
    }

    /// «Купила снова»: та же карточка (название, бренд, оттенок, фото, оценки, любимое, отметки),
    /// новая закрытая упаковка с новыми датами — снова на полке как «Новое».
    func buyAgain(purchaseDate date: Date, expiry: Date?) {
        if !packHistory.contains(where: { $0.number == packCount }), state.isActive == false {
            closeCurrentPack(discarded: false, at: finishedAt ?? .now)
        }
        // «Подарок» могли переключить уже после «Закончилось»: запоминаем за этой упаковкой.
        var history = packHistory
        if let i = history.firstIndex(where: { $0.number == packCount }) {
            history[i].isGift = isBrandGift
            packHistory = history
        }
        packCount += 1
        // Подарок закончился, а новую упаковку купила сама (QA run 10, B4).
        isBrandGift = false
        discardedAt = nil
        state = .closed
        openingDate = nil
        purchaseDate = date
        expiryDate = expiry
        finishedAt = nil
        renewedAt = .now
        remainingPercent = 100
        // Сегодняшняя отметка «Использовала» остаётся (приёмка 20, R11): купила и сразу пользуется.
        if let last = lastUsedAt, !Calendar.current.isDateInToday(last) { lastUsedAt = nil }
    }

    /// «Ещё одна такая»: отдельная закрытая карточка — всё то же, кроме дат.
    /// У подарка копия — без привязки к получению (20.12): это другая баночка, не из той посылки.
    func spareCopy() -> Product {
        let copy = duplicate(withShipment: false)
        copy.state = .closed
        copy.openingDate = nil
        copy.expiryDate = nil
        copy.purchaseDate = nil
        // Новая баночка могла стоить иначе, и траты не растут сами (решение 30.12).
        copy.price = nil
        copy.lastUsedAt = nil
        copy.usageLog = []
        copy.finishedAt = nil
        copy.renewedAt = nil
        copy.remainingPercent = 100
        copy.packCount = 1
        copy.packHistoryData = nil
        copy.createdAt = .now
        return copy
    }

    /// Любимое, которое закончилось меньше месяца назад: показываем в «Нет на полке» с «Купить снова?».
    /// Через месяц уходит в архив и пропадает из «Любимого» (признак «любимое» не стираем).
    var isRecentlyGone: Bool {
        guard !isOnShelf, let finishedAt else { return false }
        let days = Calendar.current.dateComponents([.day], from: finishedAt, to: .now).day ?? 0
        return days < Lifecycle.goneFavoriteDays
    }

    /// Сколько дней осталось до автоархива из «Обновить» (nil — не уйдёт сам).
    var daysUntilAutoArchive: Int? {
        guard state == .refill, let finishedAt, let limit = Lifecycle.refillDays else { return nil }
        let calendar = Calendar.current
        let passed = calendar.dateComponents([.day], from: calendar.startOfDay(for: finishedAt),
                                             to: calendar.startOfDay(for: .now)).day ?? 0
        return max(limit - passed, 0)
    }

    /// «250 мл», «12 шт», «3,5 г» или nil.
    var volumeText: String? {
        // У кисти объёма нет, даже если он остался от прежнего типа (R24-1).
        guard !isBrush, let volumeValue, volumeValue > 0 else { return nil }
        let number = volumeValue.formatted(.number.precision(.fractionLength(0...1)).locale(AppLocale.current))
        return "\(number) \(LD(volumeUnit))"
    }

    /// «1 290 ₽» или nil.
    var priceText: String? {
        guard let price, price > 0 else { return nil }
        // У каждого средства своя валюта; у старых без валюты — валюта по умолчанию.
        let code = currencyCode.isEmpty ? Lifecycle.defaultCurrency : currencyCode
        return Lifecycle.money(price, code: code)
    }

    /// Серая строка «1 290 ₽ · Золотое яблоко» (nil, если нечего показать).
    var priceShopLine: String? {
        if isBrandGift { return nil }
        let shopName = shop.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = [priceText, shopName.isEmpty ? nil : shopName].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Запись своей категории средства, если оно в ней лежит.
    var customCategory: CustomCategory? {
        guard !customCategoryID.isEmpty, let modelContext else { return nil }
        let id = customCategoryID
        return try? modelContext.fetch(FetchDescriptor<CustomCategory>(predicate: #Predicate { $0.id == id })).first
    }

    /// Название типа для подписей: своя категория или встроенный тип.
    var typeTitle: String { customCategory?.title ?? category.title }
    var typeSymbol: String {
        guard let custom = customCategory else { return category.iconName }
        return custom.symbol.isEmpty ? CategoryIcons.fallback : custom.symbol
    }

    /// Зона, где лежит средство: «care-face». Пусто у старых «Других», для которых зону не записали.
    func homeSectionKey(custom: [CustomCategory]) -> String {
        if let own = custom.first(where: { $0.id == customCategoryID }) { return own.sectionKey }
        if category == .other || !hasCategory { return otherSectionKey }
        return category.area.map { ShelfSection(group: category.group, area: $0).id } ?? ""
    }

    /// Ключ самой нижней категории для лимита: своя подкатегория или встроенный тип.
    var limitKey: String {
        if !customCategoryID.isEmpty { return "custom:" + customCategoryID }
        guard hasCategory else { return "type:none" }
        return Lifecycle.limitKey(category: category, customCategoryID: "", section: otherSectionKey)
    }
}

enum Lifecycle {
    /// Название для плашки «Отменить»: длинное сокращаем, чтобы было видно, куда ушло средство (QA W3).
    static func short(_ name: String, limit: Int = 22) -> String {
        name.count <= limit ? name : String(name.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    /// Ключ настройки «Сколько держать в „Обновить“» (дни; 0 — не убирать). Настройка — Pro.
    static let refillDaysKey = "refill-days"
    static let refillOptions: [Int] = [14, 30, 90, 0]
    static let defaultRefillDays = 30

    static func refillTitle(_ days: Int) -> String {
        switch days {
        case 0: L("Никогда")
        case 14: L("2 недели")
        case 30: L("Месяц##срок")
        case 90: L("3 месяца")
        default: "\(days) \(BloomFormat.days(days))"
        }
    }

    /// Срок в «Обновить» с учётом Pro; nil — не убирать.
    static var refillDays: Int? {
        guard ProAccess.isPro else { return defaultRefillDays }
        let stored = UserDefaults.standard.object(forKey: refillDaysKey) as? Int ?? defaultRefillDays
        return stored == 0 ? nil : stored
    }

    /// Валюта по умолчанию для новой цены: последняя выбранная (в карточке или в профиле), иначе — как в телефоне.
    /// Старый ключ: туда записывалась последняя выбранная валюта. Больше не читаем (20.12).
    static let legacyCurrencyKey = "currency-code"
    /// «Валюта по умолчанию» из «Настроек» профиля; пусто — валюта телефона.
    static let currencyKey = "default-currency"
    /// 20.12: вскрытие раньше покупки — мягкое предупреждение (сохранение не блокируем).
    static func openingBeforePurchaseWarning(opening: Date?, purchase: Date?) -> String? {
        guard let opening, let purchase else { return nil }
        let cal = Calendar.current
        guard cal.startOfDay(for: opening) < cal.startOfDay(for: purchase) else { return nil }
        return L("Дата вскрытия раньше даты покупки. Проверьте даты")
    }

    /// Символ валюты как в меню выбора (QA X11: ru_RU не знает ₸, ₴, ₾ и др. — брали «KZT»).
    static func symbol(for code: String) -> String {
        if let option = currencyOptions.first(where: { $0.code == code }),
           let first = option.title.split(separator: " ").first { return String(first) }
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = code; f.locale = AppLocale.current
        return f.currencySymbol ?? code
    }

    /// «1 290 ₽», «990 ₸» — число по-русски и символ из `symbol(for:)`.
    static func money(_ value: Double, code: String) -> String {
        guard AppLocale.isRussian else {
            return value.formatted(.currency(code: code).precision(.fractionLength(0...2)).locale(AppLocale.current))
        }
        let number = value.formatted(.number.precision(.fractionLength(0...2)).locale(AppLocale.current))
        return number + "\u{00A0}" + symbol(for: code)
    }
    /// Валюта новой цены (20.12): выбранная в настройках, иначе валюта телефона.
    /// Последняя выбранная в карточке больше не подставляется.
    static var defaultCurrency: String {
        let chosen = UserDefaults.standard.string(forKey: currencyKey) ?? ""
        return chosen.isEmpty ? (Locale.current.currency?.identifier ?? "RUB") : chosen
    }
    static let currencyOptions: [(code: String, title: String)] = [
        ("RUB", L("₽ Рубль")), ("USD", L("$ Доллар")), ("EUR", L("€ Евро")), ("KZT", L("₸ Тенге")), ("UAH", L("₴ Гривна")),
        ("BYN", L("Br Белорусский рубль")), ("GBP", L("£ Фунт")), ("JPY", L("¥ Иена")), ("CNY", L("¥ Юань")), ("KRW", L("₩ Вона")),
        ("TRY", L("₺ Лира")), ("PLN", L("zł Злотый")), ("BRL", L("R$ Реал")), ("GEL", L("₾ Лари")), ("AED", L("AED Дирхам")),
    ]

    /// Список для выбора валюты: известные плюс текущая, если её нет в списке (например, валюта региона телефона).
    static func currencyOptions(including code: String) -> [(code: String, title: String)] {
        guard !code.isEmpty, !currencyOptions.contains(where: { $0.code == code }) else { return currencyOptions }
        return [(code, "\(symbol(for: code)) \(code)")] + currencyOptions
    }

    /// Через сколько дней любимое из «Нет на полке» уходит в архив (и из «Любимого»).
    static let goneFavoriteDays = 30

    /// Переносит в архив всё, что пролежало в «Обновить» дольше срока. Вызывать при запуске и возврате в приложение.
    @MainActor
    static func sweep(context: ModelContext, now: Date = .now) {
        guard let limit = refillDays else { return }
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        var changed = false
        let calendar = Calendar.current
        // Старые архивные карточки без даты окончания получают её сейчас — от неё считается месяц в «Нет на полке».
        for product in products where product.state.isArchived && product.finishedAt == nil {
            product.finishedAt = now
            changed = true
        }
        for product in products where product.state == .refill {
            let finished = product.finishedAt ?? now
            if product.finishedAt == nil { product.finishedAt = now; changed = true; continue }
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: finished),
                                               to: calendar.startOfDay(for: now)).day ?? 0
            if days >= limit {
                product.state = .archived
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    // MARK: Лимит бесплатной версии

    static let freeLimit = 5

    /// Сколько раз без Pro можно взять средство по ссылке из магазина (решение 02.01).
    static let freeShopLinks = 5

    /// Сколько бесплатных импортов по ссылке осталось; nil – без ограничений (Pro).
    static func shopLinksLeft(used: Int, isPro: Bool) -> Int? {
        isPro ? nil : max(0, freeShopLinks - used)
    }

    /// Можно ли положить на полку ещё одно средство этого типа (без Pro — до 5 в самой нижней категории).
    @MainActor
    static func canAdd(key: String, context: ModelContext, excluding: Product? = nil) -> Bool {
        guard !ProAccess.isPro else { return true }
        return count(key: key, context: context, excluding: excluding) < freeLimit
    }

    @MainActor
    static func count(key: String, context: ModelContext, excluding: Product? = nil) -> Int {
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        return products.filter {
            $0.isOnShelf && $0.limitKey == key && $0.persistentModelID != excluding?.persistentModelID
        }.count
    }

    /// Типы, в которых бесплатные места заняты: в выборе типа они неактивны. С Pro пусто.
    @MainActor
    static func fullKeys(_ products: [Product]) -> Set<String> {
        guard !ProAccess.isPro else { return [] }
        return fullKeys(products, limit: freeLimit)
    }

    static func fullKeys(_ products: [Product], limit: Int) -> Set<String> {
        var counts: [String: Int] = [:]
        for p in products where p.isOnShelf { counts[p.limitKey, default: 0] += 1 }
        return Set(counts.filter { $0.value >= limit }.keys)
    }

    /// «Допользовала»: упаковки, которые закончились (не выброшенные). Старые архивные без истории — по одной.
    @MainActor
    static func usedUpTotal(context: ModelContext) -> Int {
        usedUpTotal((try? context.fetch(FetchDescriptor<Product>())) ?? [])
    }

    static func usedUpTotal(_ products: [Product]) -> Int {
        // Кисть не заканчивается: «Пора обновить» у неё в «До дна» не идёт (решение 01.01.2027).
        products.reduce(0) { sum, product in
            guard !product.isBrush else { return sum }
            let history = product.packHistory
            if history.isEmpty { return sum + (product.state == .refill || product.state == .finished ? 1 : 0) }
            // Упаковка меньше дня (ошибка или пробник) в «До дна» не идёт — как и в среднем сроке.
            return sum + history.filter { !$0.discarded && $0.days >= 1 }.count
        }
    }

    /// `section` нужен только «Другому»: в каждой зоне («Лицо», «Волосы») у него свои 5 мест.
    static func limitKey(category: ProductCategory?, customCategoryID: String, section: String = "") -> String {
        if !customCategoryID.isEmpty { return "custom:" + customCategoryID }
        guard let category else { return "type:none" }
        if category == .other { return "type:other:" + section }
        return "type:" + category.rawValue
    }
}

// MARK: - Отменить «Закончилось» / «Выбросила»

/// Тихий тост «Отменить» на 5 секунд после «Закончилось» и «Выбросила».
@MainActor
final class UndoCenter: ObservableObject {
    static let shared = UndoCenter()
    struct Item: Identifiable {
        let id = UUID()
        let message: String
        let undo: () -> Void
        /// Просто сообщение (например, «Pro подключён»): без кнопки «Отменить».
        var isInfo = false
    }
    @Published private(set) var item: Item?
    /// Сколько открыто экранов, где плашку надо показывать сверху (карточка: внизу её кнопки
    /// «Купила снова / Выбросила» и закреплённая «Использовала сегодня»). На остальных — внизу, как было.
    @Published var topPlacementScreens = 0
    /// Календарь (QA run 9, B4): внизу плашка ложилась на галочки списка дня — там она сверху,
    /// под кнопкой «Назад», поверх заголовка.
    @Published var calendarScreens = 0
    var prefersTop: Bool { topPlacementScreens > 0 || calendarScreens > 0 }
    var topInset: CGFloat { topPlacementScreens > 0 ? 62 : 112 }
    private var hideTask: Task<Void, Never>?

    /// Что сделать, когда тост ушёл сам (не отменили): например, показать праздник.
    private var onExpire: (() -> Void)?

    func offer(_ message: String, undo: @escaping () -> Void, onExpire: (() -> Void)? = nil) {
        ToastWindow.install()
        // Новый тост поверх старого: прежнее действие уже не отменят — выполняем его «после» сейчас.
        let previous = self.onExpire
        self.onExpire = nil
        previous?()
        item = Item(message: message, undo: undo)
        self.onExpire = onExpire
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            // `-toast-hold` — только для снимков: плашка не уходит сама.
            let hold = ProcessInfo.processInfo.arguments.contains("-toast-hold")
            try? await Task.sleep(for: .seconds(hold ? 600 : 8))
            guard !Task.isCancelled, let self else { return }
            withAnimation(.snappy) { self.item = nil }
            let after = self.onExpire
            self.onExpire = nil
            try? await Task.sleep(for: .milliseconds(300))
            after?()
        }
    }

    /// Короткое сообщение без отмены: тем же тостом, уходит само через 4 секунды.
    func inform(_ message: String) {
        ToastWindow.install()
        let previous = onExpire
        onExpire = nil
        previous?()
        item = Item(message: message, undo: {}, isInfo: true)
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self else { return }
            withAnimation(.snappy) { self.item = nil }
        }
    }

    func performUndo() {
        item?.undo()
        item = nil
        onExpire = nil
        hideTask?.cancel()
    }

    func clear() { item = nil }
}

extension Product {
    private struct LifecycleSnapshot {
        var state: ProductState, finishedAt: Date?, remaining: Int, history: Data?
        var discardedAt: Date? = nil, stateBeforeFinish = "", remainingBeforeFinish: Int? = nil
    }

    private var lifecycleSnapshot: LifecycleSnapshot {
        LifecycleSnapshot(state: state, finishedAt: finishedAt, remaining: remainingPercent, history: packHistoryData,
                          discardedAt: discardedAt, stateBeforeFinish: stateBeforeFinish,
                          remainingBeforeFinish: remainingBeforeFinish)
    }

    /// «Закончилось» с возможностью отменить.
    @MainActor
    func finishWithUndo(onKept: (() -> Void)? = nil) {
        let snap = lifecycleSnapshot
        markFinished()
        try? modelContext?.save()
        Haptics.success()
        // r38: средство использовано до дна — Спун на Главной в восторге; «Отменить» снимает и восторг.
        SpoonMoments.shared.celebrate(.wow)
        UndoCenter.shared.offer(L("«\(Lifecycle.short(displayName))» в «Пора обновить»"),
                                undo: { [weak self] in
                                    self?.restore(snap)
                                    SpoonMoments.shared.cancel(.wow)
                                },
                                onExpire: onKept)
    }

    /// «Статус → Архив»: в архив без записи упаковки (это не «выбросила» и не «допользовала»).
    @MainActor
    func archiveWithUndo() {
        let snap = lifecycleSnapshot
        if isOnShelf { stateBeforeFinish = state.rawValue; remainingBeforeFinish = remainingPercent }
        state = .archived
        finishedAt = .now
        try? modelContext?.save()
        UndoCenter.shared.offer(L("«\(Lifecycle.short(displayName))» в архиве")) { [weak self] in self?.restore(snap) }
    }

    /// «Выбросила» с возможностью отменить.
    @MainActor
    func discardWithUndo() {
        let snap = lifecycleSnapshot
        markDiscarded()
        try? modelContext?.save()
        Haptics.success()
        UndoCenter.shared.offer(L("«\(Lifecycle.short(displayName))» в архиве")) { [weak self] in self?.restore(snap) }
    }

    /// «Купить снова» с плашкой «Отменить»: прежняя упаковка возвращается целиком (R19-6).
    @MainActor
    func buyAgainWithUndo(purchaseDate date: Date, expiry: Date?, price newPrice: Double?, currency: String) {
        let snap = lifecycleSnapshot
        let oldPrice = price, oldCurrency = currencyCode, oldPurchase = purchaseDate, oldExpiry = expiryDate
        let oldOpening = openingDate, oldRenewed = renewedAt, oldUsed = lastUsedAt
        let oldCount = packCount, oldGift = isBrandGift
        buyAgain(purchaseDate: date, expiry: expiry)
        // Прежняя упаковка уже записана в историю со своей ценой; новая — с ценой из листа.
        price = newPrice
        if newPrice != nil { currencyCode = currency }
        try? modelContext?.save()
        UndoCenter.shared.offer(L("«\(Lifecycle.short(displayName))» снова на полке")) { [weak self] in
            guard let self else { return }
            self.price = oldPrice
            self.currencyCode = oldCurrency
            self.purchaseDate = oldPurchase
            self.expiryDate = oldExpiry
            self.openingDate = oldOpening
            self.renewedAt = oldRenewed
            self.lastUsedAt = oldUsed
            self.packCount = oldCount
            self.isBrandGift = oldGift
            self.restore(snap)
            if let context = self.modelContext { ExpiryReminders.shared.scheduleSoon(context: context) }
        }
    }

    /// «Вернуть на полку» с плашкой «Отменить».
    @MainActor
    func returnToShelfWithUndo() {
        let snap = lifecycleSnapshot
        returnToShelf()
        try? modelContext?.save()
        Haptics.success()
        UndoCenter.shared.offer(L("«\(Lifecycle.short(displayName))» снова на полке")) { [weak self] in
            guard let self else { return }
            self.restore(snap)
        }
    }

    private func restore(_ snap: LifecycleSnapshot) {
        state = snap.state
        finishedAt = snap.finishedAt
        remainingPercent = snap.remaining
        packHistoryData = snap.history
        discardedAt = snap.discardedAt
        stateBeforeFinish = snap.stateBeforeFinish
        remainingBeforeFinish = snap.remainingBeforeFinish
        try? modelContext?.save()
    }
}

// MARK: - Удаление с «Отменить»

/// Удалённое средство, которое ещё можно вернуть: полная копия всех полей (тот же uid, даты, журнал,
/// история упаковок, метрики, связь с получением). Вставляется обратно по «Отменить».
@MainActor
struct PendingDeletion {
    fileprivate let context: ModelContext
    /// Снимок вне базы: ни одной связи с объектами контекста, пока не нажали «Отменить».
    fileprivate let copy: Product
    /// Связь с получением возвращаем только после вставки копии.
    fileprivate let shipment: BrandShipment?

    func undo() {
        context.insert(copy)
        if let shipment, shipment.modelContext != nil, !shipment.isDeleted { copy.shipment = shipment }
        try? context.save()
    }
}

extension Product {
    /// Точная копия для отмены удаления: `duplicate()` плюс то, что у копии обычно новое.
    func restorableCopy() -> Product {
        let copy = duplicate(withShipment: false)
        copy.uid = uid
        copy.brandKey = brandKey
        copy.attitude = attitude
        copy.createdAt = createdAt
        copy.lastUsedAt = lastUsedAt
        copy.usageLog = usageLog
        copy.reminderAnchorAt = reminderAnchorAt
        copy.migrationVersion = migrationVersion
        copy.finishedAt = finishedAt
        copy.renewedAt = renewedAt
        copy.packCount = packCount
        copy.packHistoryData = packHistoryData
        copy.stateBeforeTesting = stateBeforeTesting
        copy.stateBeforeFinish = stateBeforeFinish
        copy.discardedAt = discardedAt
        copy.remainingBeforeFinish = remainingBeforeFinish
        copy.openingDateBeforeReset = openingDateBeforeReset
        copy.openingResetAt = openingResetAt
        copy.openedByUsageDay = openedByUsageDay
        copy.stateBeforeUsageOpen = stateBeforeUsageOpen
        return copy
    }
}

extension Lifecycle {
    /// Удалить средство сразу; вернуть его можно через `PendingDeletion.undo()`.
    @MainActor @discardableResult
    static func delete(_ product: Product, context: ModelContext) -> PendingDeletion {
        let copy = product.restorableCopy()
        let shipment = product.shipment
        context.delete(product)
        try? context.save()
        return PendingDeletion(context: context, copy: copy, shipment: shipment)
    }

    /// Удаление с плашкой «Отменить» на 5 секунд вместо «Вы уверены?».
    @MainActor
    static func deleteWithUndo(_ product: Product, context: ModelContext) {
        let name = product.displayName
        let pending = delete(product, context: context)
        ExpiryReminders.shared.scheduleSoon(context: context)
        Haptics.warning()
        UndoCenter.shared.offer(L("«\(Lifecycle.short(name))» удалено")) {
            pending.undo()
            ExpiryReminders.shared.scheduleSoon(context: context)
        }
    }
}

extension Product {
    /// «Использовала сегодня» с плашкой «Отменить»: отмена снимает отметку и откатывает вскрытие,
    /// если его поставила эта отметка (1.2 (19): нажала случайно на закрытом — срок не портится).
    @MainActor
    func markUsedWithUndo() {
        let log = usageLog, last = lastUsedAt, savedState = state, opened = openingDate
        let anchor = reminderAnchorAt, openedDay = openedByUsageDay, before = stateBeforeUsageOpen
        let wasOpen = !isUnopened
        markUsed()
        try? modelContext?.save()
        if let context = modelContext { ExpiryReminders.shared.scheduleSoon(context: context) }
        Haptics.soft()
        let name = Lifecycle.short(displayName)
        UndoCenter.shared.offer(wasOpen ? L("«\(name)» отмечено") : L("«\(name)» открыто и отмечено")) { [weak self] in
            guard let self else { return }
            self.usageLog = log
            self.lastUsedAt = last
            self.state = savedState
            self.openingDate = opened
            self.reminderAnchorAt = anchor
            self.openedByUsageDay = openedDay
            self.stateBeforeUsageOpen = before
            try? self.modelContext?.save()
            if let context = self.modelContext { ExpiryReminders.shared.scheduleSoon(context: context) }
        }
    }

    /// Смена статуса с плашкой «Отменить» (QA run 9, B2): «Открыто → Новое» убирает дату вскрытия,
    /// отмена возвращает и статус, и дату.
    @MainActor
    func changeStateWithUndo(to newState: ProductState) {
        let savedState = state, opened = openingDate, finished = finishedAt
        let before = openingDateBeforeReset, resetAt = openingResetAt
        let dropsOpening = stateChangeDropsOpening(newState)
        changeState(to: newState)
        try? modelContext?.save()
        guard dropsOpening else { return }
        UndoCenter.shared.offer(L("«\(Lifecycle.short(displayName))» снова новое")) { [weak self] in
            guard let self else { return }
            self.state = savedState
            self.openingDate = opened
            self.finishedAt = finished
            self.openingDateBeforeReset = before
            self.openingResetAt = resetAt
            try? self.modelContext?.save()
        }
    }

    /// Снять отметку «Использовала» за день — с плашкой «Отменить» (вернёт отметку и время последнего использования).
    @MainActor
    func unmarkUsedWithUndo(on date: Date) {
        let log = usageLog, last = lastUsedAt, savedState = state, opened = openingDate
        let openedDay = openedByUsageDay, before = stateBeforeUsageOpen
        unmarkUsed(on: date)
        try? modelContext?.save()
        if let context = modelContext { ExpiryReminders.shared.scheduleSoon(context: context) }
        Haptics.selection()
        UndoCenter.shared.offer(L("Отметка снята")) { [weak self] in
            guard let self else { return }
            self.usageLog = log
            self.lastUsedAt = last
            self.state = savedState
            self.openingDate = opened
            self.openedByUsageDay = openedDay
            self.stateBeforeUsageOpen = before
            try? self.modelContext?.save()
            if let context = self.modelContext { ExpiryReminders.shared.scheduleSoon(context: context) }
        }
    }
}

import SwiftUI

/// Серо-оранжевая строка-предупреждение под полем: не ошибка, просто «проверьте».
struct SoftDateWarning: View {
    let text: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                .font(.system(size: 13, weight: .medium))
            Text(text)
                .font(.app(size: 13))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.bloomMuted)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("opening-before-purchase")
    }
}
