import Foundation
import SwiftData

@Model
final class Product {
    var name: String = ""
    var brand: String = ""
    var brandKey: String = ""
    var category: ProductCategory = ProductCategory.other
    var hasCategory: Bool = false
    var customCategoryID: String = ""
    var source: ProductSource = ProductSource.bought
    var state: ProductState = ProductState.closed
    var attitude: Attitude = Attitude.undecided

    @Attribute(.externalStorage)
    var photoData: Data?

    var purchaseDate: Date?
    var openingDate: Date?
    var expiryDate: Date?
    var paoMonths: Int = 0
    var lastUsedAt: Date?
    /// Календарь (макет): дни, когда отмечала «Использовала». Одна запись на день.
    var usageLog: [Date] = []
    /// Когда последний раз меняли напоминание или срок: от этого дня считаем «завтра»,
    /// если «за N дней» уже прошло (QA M2). nil — старые записи.
    var reminderAnchorAt: Date?
    /// «Другое», выбранное внутри зоны (например, Уход → Лицо): id этой зоны, чтобы средство осталось в ней.
    /// Пусто — общее «Другое» в «Своих разделах».
    var otherSectionKey: String = ""

    var rating: Int = 0
    var reviewText: String = ""
    var storageLocation: String = ""
    var tags: [String] = []
    var quantity: Int = 1
    /// Оттенок декоративного средства: название/номер и цвет образца ("#RRGGBB" или пусто).
    var shade: String = ""
    var shadeHex: String = ""

    var isFavorite: Bool = false
    var isBrandGift: Bool = false
    var needsReview: Bool = false
    var isDisliked: Bool = false
    var customBadgeIDs: [String] = []
    var migrationVersion: Int = 1

    /// Стабильный идентификатор для локальных уведомлений (пустой у старых записей — заполняет AppBootstrap).
    var uid: String = ""
    /// Напоминание о сроке для этого средства.
    var reminderEnabled: Bool = true
    /// За сколько дней до конца срока напомнить (0 — в день окончания).
    var reminderLeadDays: Int = 30
    /// Час напоминания (0...23).
    var reminderHour: Int = 10

    var createdAt: Date = Date.now

    // MARK: Жизненный цикл «Закончилось → Обновить → Купила снова»
    /// Когда средство закончилось (или его выбросили). Пусто, пока оно на полке.
    var finishedAt: Date?
    /// Когда купила снова: карточка снова «Новое» неделю.
    var renewedAt: Date?
    /// Какая по счёту упаковка (1 — первая).
    var packCount: Int = 1
    /// Прошлые упаковки (JSON `[PackRecord]`).
    var packHistoryData: Data?

    /// Сколько осталось, 0...100 с шагом 5.
    var remainingPercent: Int = 100

    /// Объём: необязательный, по умолчанию пусто. Единица — `VolumeUnit.rawValue`.
    var volumeValue: Double?
    var volumeUnit: String = L("мл")

    /// Цена и магазин — только для себя: одна серая строка в карточке.
    var price: Double?
    var currencyCode: String = ""
    var shop: String = ""

    /// Не используется с 1.2 (18): цвет карточки из фото убран. Поле оставлено ради совместимости хранилища.
    var photoPaletteHex: [String] = []
    /// Статус до включения «Тестирую» (чтобы вернуть «Постоянный уход» после выключения).
    var stateBeforeTesting: String = ""
    /// 1.2 (19): день, когда отметка «Использовала» вскрыла средство, и статус до этого.
    /// Сняли отметку за этот день — вскрытие откатывается (средство снова «Новое»).
    var openedByUsageDay: Date? = nil
    /// QA X1: день, когда средство вскрыли вместе со значком «Постоянный уход» («Открыть сегодня»).
    /// Сняли значок — это вскрытие откатывается.
    var permanentOpenedDay: Date? = nil
    /// QA run 9, B2: дата вскрытия, убранная сменой «Открыто → Новое», и когда это было.
    /// Если в тот же день вернуть «Открыто», прежняя дата возвращается.
    var openingDateBeforeReset: Date? = nil
    /// «Вернуть на полку» (20.12): статус и остаток до «Закончилось»/«Выбросила»/«Архив».
    var stateBeforeFinish: String = ""
    /// Когда выбросила (nil — не выбрасывала): подписи архивной карточки (QA run 10, B8).
    var discardedAt: Date? = nil
    var remainingBeforeFinish: Int? = nil
    var openingResetAt: Date? = nil
    var stateBeforeUsageOpen: String = ""
    /// r32: блок «Дополнить карточку» скрыт крестиком для этого средства навсегда.
    var hidesCompletionHints: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \ProductMetric.product)
    var metricRatings: [ProductMetric]? = []

    var shipment: BrandShipment?

    init(name: String = "", brand: String = "") {
        self.name = name
        self.brand = brand
        self.brandKey = Brand.key(for: brand)
        self.uid = UUID().uuidString
    }

    var displayName: String {
        name.isEmpty ? L("Без названия") : name
    }


    var isOpened: Bool {
        openingDate != nil || state.impliesOpened
    }

    var paoExpiryDate: Date? {
        guard let openingDate, paoMonths > 0 else { return nil }
        return Calendar.current.date(byAdding: .month, value: paoMonths, to: openingDate)
    }

    /// Кисть: без срока, объёма, оттенка и остатка (решение 30.12).
    var isBrush: Bool { customCategoryID.isEmpty && category.isBrush }

    var effectiveExpiry: Date? {
        if isBrush { return nil }
        return [expiryDate, paoExpiryDate].compactMap { $0 }.min()
    }

    var daysUntilExpiry: Int? {
        guard let effectiveExpiry else { return nil }
        // Чтение дня подписывает экран на смену даты.
        _ = DayClock.shared.today
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: .now),
            to: calendar.startOfDay(for: effectiveExpiry)
        ).day
    }

    func metricValue(for key: String) -> Int {
        metricRatings?.first { $0.key == key }?.value ?? 0
    }

    /// Показатель в процентах 0–100; nil — не оценён. Старые оценки 1–5 читаются как ×20.
    func metricPercent(for key: String) -> Int? {
        guard let metric = metricRatings?.first(where: { $0.key == key }) else { return nil }
        if let percent = metric.percent { return percent }
        return metric.value > 0 ? metric.value * 20 : nil
    }

    /// nil — сбросить оценку. `value` (1–5) держим в согласии для старых экранов («Лучшие средства»).
    func setMetricPercent(_ key: String, percent: Int?, context: ModelContext) {
        if let existing = metricRatings?.first(where: { $0.key == key }) {
            if let percent {
                existing.percent = percent
                existing.value = max(1, Int((Double(percent) / 20).rounded(.up)))
            } else {
                metricRatings?.removeAll { $0.persistentModelID == existing.persistentModelID }
                context.delete(existing)
            }
            return
        }
        guard let percent else { return }
        let rating = ProductMetric(key: key, value: max(1, Int((Double(percent) / 20).rounded(.up))), product: self)
        rating.percent = percent
        metricRatings?.append(rating)
        context.insert(rating)
    }

    func setMetric(_ key: String, value: Int, context: ModelContext) {
        if let existing = metricRatings?.first(where: { $0.key == key }) {
            if value == 0 {
                metricRatings?.removeAll { $0.persistentModelID == existing.persistentModelID }
                context.delete(existing)
            } else {
                existing.value = value
            }
            return
        }
        guard value > 0 else { return }
        let rating = ProductMetric(key: key, value: value, product: self)
        metricRatings?.append(rating)
        context.insert(rating)
    }

    func setOpened(_ opened: Bool, date: Date = .now) {
        if opened {
            if openingDate == nil { openingDate = date }
            if state != .testing && state != .permanentCare {
                state = .open
            }
        } else {
            openingDate = nil
            if state.impliesOpened { state = .closed }
        }
    }

    func changeState(to newState: ProductState) {
        let previousOpening = openingDate
        state = newState
        // QA X1: «Постоянный уход» сам по себе средство не вскрывает — дату ставит только явный выбор.
        if newState.impliesOpened, newState != .permanentCare {
            if openingDate == nil { openingDate = restorableOpeningDate ?? .now }
            openingDateBeforeReset = nil
            openingResetAt = nil
        } else if newState == .closed || newState == .awaitingTesting {
            if let previousOpening {
                openingDateBeforeReset = previousOpening
                openingResetAt = .now
            }
            openingDate = nil
        }
    }

    /// Дата вскрытия, убранная сегодня случайным «Новое», — её и вернём при «Открыто».
    var restorableOpeningDate: Date? {
        guard let date = openingDateBeforeReset, let at = openingResetAt,
              Calendar.current.isDateInToday(at) else { return nil }
        return date
    }

    /// Смена статуса уберёт дату вскрытия — спрашиваем (QA run 9, B2).
    func stateChangeDropsOpening(_ newState: ProductState) -> Bool {
        openingDate != nil && (newState == .closed || newState == .awaitingTesting)
    }

    /// `withShipment: false` — копия не связана ни с чем в базе и поэтому не вставляется в неё сама
    /// (QA run 10, B1: связь с получением сразу вставляла копию, и удалённый подарок оставался).
    func duplicate(withShipment: Bool = true) -> Product {
        let copy = Product(name: name, brand: brand)
        copy.category = category
        copy.hasCategory = hasCategory
        copy.customCategoryID = customCategoryID
        copy.otherSectionKey = otherSectionKey
        copy.source = source
        copy.state = state
        copy.photoData = photoData
        copy.purchaseDate = purchaseDate
        copy.openingDate = openingDate
        copy.expiryDate = expiryDate
        copy.paoMonths = paoMonths
        copy.rating = rating
        copy.reviewText = reviewText
        copy.storageLocation = storageLocation
        copy.tags = tags
        copy.shade = shade
        copy.shadeHex = shadeHex
        copy.isFavorite = isFavorite
        copy.isBrandGift = isBrandGift
        copy.needsReview = needsReview
        copy.isDisliked = isDisliked
        copy.customBadgeIDs = customBadgeIDs
        copy.reminderEnabled = reminderEnabled
        copy.reminderLeadDays = reminderLeadDays
        copy.reminderHour = reminderHour
        copy.quantity = quantity
        if withShipment { copy.shipment = shipment }
        copy.remainingPercent = remainingPercent
        copy.volumeValue = volumeValue
        copy.volumeUnit = volumeUnit
        copy.price = price
        copy.currencyCode = currencyCode
        copy.shop = shop
        copy.photoPaletteHex = photoPaletteHex
        for rating in metricRatings ?? [] {
            // S3: вместе с процентом — иначе копия пересчитывала бы старое value × 20.
            let ratingCopy = ProductMetric(key: rating.key, value: rating.value, product: copy)
            ratingCopy.percent = rating.percent
            copy.metricRatings?.append(ratingCopy)
        }
        return copy
    }
}

extension Product {
    /// Группа на полке с учётом «Другого» внутри зоны.
    var zoneGroup: BeautyGroup {
        // Своя категория принадлежит разделу, в котором её создали (R19-3).
        if let own = customCategory,
           let group = BeautyGroup.allCases.first(where: { own.sectionKey.hasPrefix($0.rawValue + "-") }) { return group }
        if category == .other, customCategoryID.isEmpty, let s = TaxonomyCatalog.section(id: otherSectionKey) { return s.group }
        return category.group
    }

    /// «Использовала сегодня»: время последнего использования + день в журнал для календаря.
    func markUsed(_ date: Date = .now) {
        // Решение основательницы: отметили «Новое» — значит, вскрыли: «Открыто», дата вскрытия — сегодня.
        if usageWillOpen(on: date) {
            openedByUsageDay = Calendar.current.startOfDay(for: date)
            stateBeforeUsageOpen = state.rawValue
            if state == .permanentCare { openingDate = date } else { setOpened(true, date: date) }
            // QA V15: вскрыли — срок мог измениться; напоминание считаем от этого момента.
            reminderAnchorAt = .now
        }
        // Дни отмечают и от новых к старым: вскрытие, поставленное отметкой, сдвигается на более ранний день (R21-6).
        else if let opened = openedByUsageDay, belongsToPack(date), Calendar.current.startOfDay(for: date) < opened,
                openingDate.map({ Calendar.current.isDate($0, inSameDayAs: opened) }) ?? false {
            openingDate = date
            openedByUsageDay = Calendar.current.startOfDay(for: date)
            reminderAnchorAt = .now
        }
        // Отметка за прошедший день (календарь) не отменяет более позднюю.
        lastUsedAt = max(lastUsedAt ?? date, date)
        let day = Calendar.current.startOfDay(for: date)
        if !usageLog.contains(day) { usageLog.append(day) }
    }

    /// Снять отметку «Использовала» за день (календарь).
    func unmarkUsed(on date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        usageLog.removeAll { Calendar.current.isDate($0, inSameDayAs: day) }
        if let last = lastUsedAt, Calendar.current.isDate(last, inSameDayAs: day) {
            lastUsedAt = usageLog.max()
        }
        // 1.2 (19): вскрытие поставила именно эта отметка — откатываем его (дата вскрытия и статус).
        if let openedDay = openedByUsageDay, Calendar.current.isDate(openedDay, inSameDayAs: day) {
            // Дальше есть другие отметки: средство остаётся открытым, вскрытие переходит на первую из них (R21-6).
            if let next = usageLog.filter({ $0 > day }).min() {
                if let opened = openingDate, Calendar.current.isDate(opened, inSameDayAs: day) {
                    openingDate = next
                    openedByUsageDay = next
                }
                return
            }
            if let opened = openingDate, Calendar.current.isDate(opened, inSameDayAs: day) { openingDate = nil }
            if state == .open { state = ProductState(rawValue: stateBeforeUsageOpen) ?? .closed }
            openedByUsageDay = nil
            stateBeforeUsageOpen = ""
            return
        }
        // QA run 9, B3: вскрытие, поставленное вручную, снятие отметки не трогает —
        // откатываем только то, что поставила сама отметка (openedByUsageDay выше).
    }

    /// Отметка «Использовала» вскроет средство (оно «Новое»): спрашиваем «Открыть сегодня и отметить?».
    var usageWillOpen: Bool { isUnopened }

    /// То же для выбранного дня: отметка до покупки новой упаковки относится к прежней и новую не вскрывает.
    func usageWillOpen(on date: Date) -> Bool { isUnopened && belongsToPack(date) }

    private func belongsToPack(_ date: Date) -> Bool {
        renewedAt.map { Calendar.current.startOfDay(for: date) >= Calendar.current.startOfDay(for: $0) } ?? true
    }

    /// На полке и ещё не вскрыто. «Постоянный уход» без даты вскрытия — тоже не вскрыто (QA X1).
    var isUnopened: Bool {
        state.isActive && (!state.impliesOpened || (state == .permanentCare && openingDate == nil))
    }

    func wasUsed(on date: Date) -> Bool {
        let day = Calendar.current.startOfDay(for: date)
        return usageLog.contains(day) || (lastUsedAt.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false)
    }
}
