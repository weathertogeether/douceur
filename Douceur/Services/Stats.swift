import Foundation

/// Статистика (вариант C): траты, «До дна», «Истёк срок», серия дней, любимые бренды, «Чаще всего».
/// Считается из того, что уже есть в базе; ничего не хранит.
struct StatsSummary {
    enum Period: String, CaseIterable, Identifiable {
        case month, year
        var id: String { rawValue }
        var title: String { self == .month ? L("Месяц") : L("Год") }
    }

    struct Spend {
        /// Сумма в основной валюте и разбивка по группам.
        var mainCurrency: String
        var mainTotal: Double = 0
        var care: Double = 0
        var makeup: Double = 0
        var other: Double = 0
        /// Покупки в других валютах — отдельно, без пересчёта (курсов в приложении нет).
        var otherCurrencies: [(code: String, total: Double)] = []
        var isEmpty: Bool { mainTotal == 0 && otherCurrencies.isEmpty }
    }

    struct Usage: Identifiable {
        let product: Product
        let count: Int
        var id: ObjectIdentifier { ObjectIdentifier(product) }
    }

    let period: Period
    let interval: DateInterval
    let spend: Spend
    let finished: Int
    let finishedPrevious: Int
    let expired: Int
    /// Для списков по нажатию на плитки «До дна» и «По сроку».
    let finishedProducts: [Product]
    let expiredProducts: [Product]
    let streak: Int
    /// Сколько из последних 7 дней (включая сегодня) была отметка «Использовала». Пропуски ничего не обнуляют.
    let daysWithCareLastWeek: Int
    /// Последние 14 дней (две недели с понедельника): была ли отметка; nil — день ещё не наступил.
    let twoWeeks: [Bool?]
    let topBrands: [(name: String, count: Int)]
    let mostUsed: [Usage]

    /// Данных мало — показываем Спуна вместо пустых плиток.
    var isSparse: Bool { spend.isEmpty && finished == 0 && expired == 0 && daysWithCareLastWeek == 0 && mostUsed.isEmpty }

    init(products: [Product], period: Period, now: Date = .now, calendar: Calendar = .current) {
        self.period = period
        let unit: Calendar.Component = period == .month ? .month : .year
        let current = calendar.dateInterval(of: unit, for: now) ?? DateInterval(start: now, duration: 1)
        interval = current
        let previousStart = calendar.date(byAdding: unit, value: -1, to: current.start) ?? current.start
        let previous = calendar.dateInterval(of: unit, for: previousStart) ?? current

        // Траты: каждая упаковка в день её покупки (прошлые — из истории, текущая — с карточки), подарки не считаем.
        // Основная валюта — та, в которой больше всего покупок за период. QA V16: при равенстве — валюта
        // устройства, если она среди покупок, иначе первая по алфавиту (одинаково при каждом запуске).
        let fallback = Lifecycle.defaultCurrency
        let bought: [(product: Product, purchase: Product.Purchase)] = products.flatMap { p in
            p.purchases.filter { !$0.isGift && current.contains($0.date) }.map { (p, $0) }
        }
        let counts = Dictionary(grouping: bought, by: { $0.purchase.currencyCode }).mapValues(\.count)
        let top = counts.values.max() ?? 0
        let leaders = counts.filter { $0.value == top }.map(\.key)
        let main = leaders.contains(fallback) ? fallback : (leaders.sorted().first ?? fallback)
        var spend = Spend(mainCurrency: main)
        var others: [String: Double] = [:]
        for (p, purchase) in bought {
            if purchase.currencyCode == main {
                spend.mainTotal += purchase.price
                switch p.zoneGroup {
                case .care: spend.care += purchase.price
                case .makeup: spend.makeup += purchase.price
                default: spend.other += purchase.price
                }
            } else {
                others[purchase.currencyCode, default: 0] += purchase.price
            }
        }
        spend.otherCurrencies = others.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        self.spend = spend

        // «До дна»: упаковки, которые закончились (не выброшены), в этот и в прошлый период.
        // Кисти сюда не входят: они не заканчиваются.
        let usable = products.filter { !$0.isBrush }
        let records = usable.flatMap(\.packHistory).filter { !$0.discarded }
        finished = records.filter { current.contains($0.end) }.count
        finishedPrevious = records.filter { previous.contains($0.end) }.count
        finishedProducts = usable
            .filter { $0.packHistory.contains { !$0.discarded && current.contains($0.end) } }
            .sorted { ($0.finishedAt ?? .distantPast) > ($1.finishedAt ?? .distantPast) }

        // «Выброшено» (приёмка 21, R12-2): всё выброшенное в этом периоде — «Выбросить» (и до срока тоже)
        // и просроченные, убранные в архив. Закончившиеся до дна сюда не входят.
        expiredProducts = products.filter { p in
            if p.packHistory.contains(where: { $0.discarded && current.contains($0.end) }) { return true }
            // Допользованное до дна ушло в архив само: оно уже в «До дна» (R19-5).
            if p.packHistory.contains(where: { $0.number == p.packCount && !$0.discarded }) { return false }
            guard p.state == .archived, let gone = p.finishedAt, current.contains(gone),
                  let e = p.effectiveExpiry else { return false }
            return e <= gone
        }
        .sorted { ($0.finishedAt ?? .distantPast) > ($1.finishedAt ?? .distantPast) }
        expired = expiredProducts.count

        // Серия: дни подряд с отметкой «Использовала», до сегодня (если сегодня ещё нет — до вчера).
        let usedDays = Set(products.flatMap(\.usageLog).map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: now)
        var day = usedDays.contains(today) ? today : (calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        var streak = 0
        while usedDays.contains(day) {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        self.streak = streak
        daysWithCareLastWeek = (0..<7).filter { i in
            guard let d = calendar.date(byAdding: .day, value: -i, to: today) else { return false }
            return usedDays.contains(d)
        }.count

        // Две недели с понедельника: прошлая и текущая.
        var mondayCal = calendar
        mondayCal.firstWeekday = 2
        let weekStart = mondayCal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let start = calendar.date(byAdding: .day, value: -7, to: weekStart) ?? weekStart
        twoWeeks = (0..<14).map { i in
            let d = calendar.date(byAdding: .day, value: i, to: start) ?? start
            return d > today ? nil : usedDays.contains(d)
        }

        // Любимые бренды — по числу средств на полке.
        var byBrand: [String: (name: String, count: Int)] = [:]
        for p in products where p.state.isActive {
            let name = p.brand.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let key = name.lowercased()
            byBrand[key] = (byBrand[key]?.name ?? name, (byBrand[key]?.count ?? 0) + 1)
        }
        topBrands = Array(byBrand.values.sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }.prefix(3))

        // «Чаще всего» — по отметкам «Использовала» за период.
        mostUsed = Array(products.compactMap { p -> Usage? in
            let n = p.usageLog.filter { current.contains($0) }.count
            return n > 0 ? Usage(product: p, count: n) : nil
        }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.product.displayName < $1.product.displayName }
        .prefix(3))
    }
}
