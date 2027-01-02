import XCTest
import SwiftData
import SwiftUI
@testable import Douceur

final class ProductTests: XCTestCase {
    func testOpeningPeriodAndGeneralExpiryUseEarliestDate() {
        let calendar = Calendar.current
        let opening = Date(timeIntervalSince1970: 1_700_000_000)
        let sixMonths = calendar.date(byAdding: .month, value: 6, to: opening)
        let oneYear = calendar.date(byAdding: .year, value: 1, to: opening)
        let product = Product(name: "Сыворотка")
        product.openingDate = opening
        product.paoMonths = 6
        product.expiryDate = oneYear

        XCTAssertEqual(product.paoExpiryDate, sixMonths)
        XCTAssertEqual(product.effectiveExpiry, sixMonths)

        let oneMonth = calendar.date(byAdding: .month, value: 1, to: opening)
        product.expiryDate = oneMonth
        XCTAssertEqual(product.effectiveExpiry, oneMonth)
    }

    func testOpeningBadgeSynchronizesDateAndStatus() {
        let product = Product(name: "Крем")
        let opening = Date(timeIntervalSince1970: 1_700_000_000)
        product.setOpened(true, date: opening)
        XCTAssertTrue(product.isOpened)
        XCTAssertEqual(product.openingDate, opening)
        XCTAssertEqual(product.state, .open)

        product.state = .testing
        product.setOpened(true)
        XCTAssertEqual(product.state, .testing)

        product.setOpened(false)
        XCTAssertFalse(product.isOpened)
        XCTAssertNil(product.openingDate)
        XCTAssertEqual(product.state, .closed)
    }

    func testDuplicateHasIndependentValuesAndMetrics() {
        let product = Product(name: "Сыворотка", brand: "CeraVe")
        product.category = .serum
        product.hasCategory = true
        product.isFavorite = true
        product.customBadgeIDs = ["travel"]
        product.metricRatings = [ProductMetric(key: "hydration", value: 4)]

        let copy = product.duplicate()
        copy.isFavorite = false
        copy.customBadgeIDs.removeAll()
        copy.metricRatings?.first?.value = 1
        copy.reviewText = "Другой экземпляр"

        XCTAssertTrue(product.isFavorite)
        XCTAssertTrue(copy.hasCategory)
        XCTAssertEqual(product.customBadgeIDs, ["travel"])
        XCTAssertEqual(product.metricValue(for: "hydration"), 4)
        XCTAssertEqual(copy.metricValue(for: "hydration"), 1)
        XCTAssertTrue(product.reviewText.isEmpty)
    }

    /// QA run-3 S3: «Ещё одна такая» копирует проценты показателей, любимое и бренд — без дат, использования и остатка.
    func testSpareCopyKeepsMetricPercentsButNotUsage() {
        let product = Product(name: "Noni", brand: "celimax")
        product.isFavorite = true
        let metric = ProductMetric(key: "hydration", value: 5)
        metric.percent = 94
        product.metricRatings = [metric]
        product.markUsed()
        product.remainingPercent = 40
        product.openingDate = .now
        product.state = .open

        let spare = product.spareCopy()
        XCTAssertEqual(spare.metricRatings?.first?.percent, 94)
        XCTAssertTrue(spare.isFavorite)
        XCTAssertEqual(spare.brand, "celimax")
        XCTAssertNil(spare.openingDate)
        XCTAssertNil(spare.lastUsedAt)
        XCTAssertTrue(spare.usageLog.isEmpty)
        XCTAssertEqual(spare.remainingPercent, 100)
        XCTAssertEqual(spare.state, .closed)
    }

    /// «Другое», выбранное в Уход → Лицо, остаётся в этой зоне.
    func testOtherInsideZoneStaysInZone() {
        let product = Product(name: "Патчи")
        product.category = .other
        product.otherSectionKey = "care-face"
        let careFace = TaxonomyCatalog.section(id: "care-face")
        XCTAssertTrue(CustomTaxonomy.product(product, belongsTo: "care-face", builtIn: careFace, categories: []))
        XCTAssertEqual(product.zoneGroup, .care)
    }

    /// QA M2: «за 30 дней», когда до срока 12, — напоминание завтра, а не в день окончания.
    @MainActor
    func testReminderLeadPassedFiresNextDay() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let product = Product(name: "Крем")
        product.createdAt = calendar.date(byAdding: .month, value: -6, to: today)!
        product.expiryDate = calendar.date(byAdding: .day, value: 12, to: today)
        product.reminderEnabled = true
        product.reminderLeadDays = 30
        product.reminderHour = 10
        product.reminderAnchorAt = .now
        let fire = ExpiryReminders.fireDate(for: product)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        XCTAssertNotNil(fire)
        XCTAssertTrue(calendar.isDate(fire!, inSameDayAs: tomorrow))
    }

    /// R18-17: после полуночи экраны узнают о новом дне.
    @MainActor
    func testDayClockMovesOnlyOnNewDay() {
        let clock = DayClock()
        let day = clock.today
        clock.refresh(now: day.addingTimeInterval(3600))
        XCTAssertEqual(clock.today, day)
        clock.refresh(now: Calendar.current.date(byAdding: .day, value: 1, to: day)!)
        XCTAssertNotEqual(clock.today, day)
    }

    /// Без Pro тип закрывается на пятом средстве; закончившиеся места не занимают.
    func testFullKeysCountOnlyShelf() {
        let serums = (0..<5).map { i -> Product in
            let p = Product(name: "С\(i)"); p.category = .serum; p.hasCategory = true; return p
        }
        let key = Lifecycle.limitKey(category: .serum, customCategoryID: "")
        XCTAssertEqual(Lifecycle.fullKeys(serums, limit: 5), [key])
        serums[0].changeState(to: .finished)
        XCTAssertTrue(Lifecycle.fullKeys(serums, limit: 5).isEmpty)
    }

    /// Сборка 26 хранила у «Поездки» обложку «по теме»: теперь одна, ночное небо. Выбранную вручную не трогаем.
    @MainActor
    func testTripCoverBecomesNightSky() throws {
        XCTAssertEqual(CollectionCover.find("auto-stars").id, "dark-stars")
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: CollectionMigration.autoCoverFlag)
        defer { defaults.set(saved, forKey: CollectionMigration.autoCoverFlag) }
        defaults.set(true, forKey: CollectionMigration.autoCoverFlag)
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self, ProductCollection.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let trip = ProductCollection(name: "Поездка", coverID: "auto-stars", isBuiltIn: true)
        context.insert(trip)
        CollectionMigration.ensureTrip(context: context)
        XCTAssertEqual(trip.coverID, "dark-stars")
        trip.coverID = "mint-mousse"
        CollectionMigration.ensureTrip(context: context)
        XCTAssertEqual(trip.coverID, "mint-mousse")
    }

    /// Календарь: у старых записей последний день «Использовала» переносится в журнал один раз, без дублей.
    @MainActor
    func testUsageLogMigrationFromLastUsed() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let old = Product(name: "Старый крем")
        old.lastUsedAt = Calendar.current.date(byAdding: .day, value: -3, to: .now)
        let fresh = Product(name: "Новый")
        fresh.markUsed()
        context.insert(old); context.insert(fresh)
        AppBootstrap.migrateUsageLog(context: context)
        AppBootstrap.migrateUsageLog(context: context)
        XCTAssertEqual(old.usageLog.count, 1)
        XCTAssertTrue(old.wasUsed(on: old.lastUsedAt!))
        XCTAssertEqual(fresh.usageLog.count, 1)
    }

    func testMarkUsedOpensNewProductAndUnmarkRemovesDay() {
        let product = Product(name: "Новый крем")
        XCTAssertFalse(product.state.impliesOpened)
        XCTAssertNil(product.openingDate)
        product.markUsed()
        XCTAssertEqual(product.state, .open)
        XCTAssertNotNil(product.openingDate)
        XCTAssertTrue(product.wasUsed(on: .now))

        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now)!
        product.markUsed(yesterday)
        product.unmarkUsed(on: .now)
        XCTAssertFalse(product.wasUsed(on: .now))
        XCTAssertTrue(product.wasUsed(on: yesterday))
        XCTAssertTrue(Calendar.current.isDate(product.lastUsedAt!, inSameDayAs: yesterday))
    }

    @MainActor
    func testDeletingCustomCategoryKeepsProductsInParentSection() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let face = ShelfSection(group: .makeup, area: .face)
        let category = CustomCategory(title: "Кушоны", sectionKey: face.id)
        let product = Product(name: "Кушон")
        product.customCategoryID = category.id
        product.hasCategory = false
        context.insert(category); context.insert(product)
        CustomTaxonomy.delete(category: category, products: [product], context: context)
        XCTAssertEqual(product.customCategoryID, "")
        XCTAssertEqual(product.category, .other)
        XCTAssertEqual(product.otherSectionKey, face.id)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Product>()).count, 1)
    }

    @MainActor
    func testReminderAnchorMigrationSetsMissingAnchorsOnly() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let old = Product(name: "Старый")
        let anchored = Product(name: "С якорем")
        let earlier = Date(timeIntervalSince1970: 1_700_000_000)
        anchored.reminderAnchorAt = earlier
        context.insert(old); context.insert(anchored)
        let now = Date()
        AppBootstrap.migrateReminderAnchor(context: context, now: now)
        XCTAssertEqual(old.reminderAnchorAt, now)
        XCTAssertEqual(anchored.reminderAnchorAt, earlier)
    }

    func testStatsSpendSeparatesCurrenciesAndSkipsGifts() {
        let now = Date()
        let rub = Product(name: "Крем"); rub.price = 1000; rub.currencyCode = "RUB"; rub.purchaseDate = now
        let rub2 = Product(name: "Тушь"); rub2.price = 500; rub2.currencyCode = "RUB"; rub2.purchaseDate = now
        let sgd = Product(name: "Сыворотка"); sgd.price = 85; sgd.currencyCode = "SGD"; sgd.purchaseDate = now
        let gift = Product(name: "Подарок"); gift.price = 9000; gift.currencyCode = "RUB"; gift.isBrandGift = true; gift.purchaseDate = now
        let old = Product(name: "Давно"); old.price = 700; old.currencyCode = "RUB"
        old.purchaseDate = Calendar.current.date(byAdding: .year, value: -2, to: now)
        rub2.packHistory = [PackRecord(number: 1, start: now.addingTimeInterval(-86_400 * 40), end: now)]
        rub.usageLog = [now]

        let stats = StatsSummary(products: [rub, rub2, sgd, gift, old], period: .month, now: now)
        XCTAssertEqual(stats.spend.mainCurrency, "RUB")
        XCTAssertEqual(stats.spend.mainTotal, 1500)
        XCTAssertEqual(stats.spend.otherCurrencies.count, 1)
        XCTAssertEqual(stats.spend.otherCurrencies.first?.code, "SGD")
        XCTAssertEqual(stats.spend.otherCurrencies.first?.total, 85)
        XCTAssertEqual(stats.finished, 1)
        XCTAssertEqual(stats.streak, 1)
        XCTAssertEqual(stats.daysWithCareLastWeek, 1)
        XCTAssertEqual(stats.mostUsed.first?.product.name, "Крем")
        XCTAssertFalse(stats.isSparse)
        XCTAssertTrue(StatsSummary(products: [], period: .year, now: now).isSparse)
    }

    func testPackPriceGoesToHistoryAndStatsCountAllPacks() {
        // Середина года: 1 января «вчерашняя» покупка попадала в прошлый год, и тест падал.
        let now = Calendar.current.date(from: DateComponents(year: 2027, month: 6, day: 15, hour: 12))!
        let product = Product(name: "Тонер")
        product.price = 1000; product.currencyCode = "RUB"
        product.purchaseDate = Calendar.current.date(byAdding: .day, value: -1, to: now)
        product.markFinished(at: now)
        XCTAssertEqual(product.packHistory.first?.price, 1000)
        XCTAssertEqual(product.packHistory.first?.currencyCode, "RUB")
        XCTAssertEqual(product.purchases.count, 1, "Закрытая упаковка не считается второй раз с карточки")

        product.buyAgain(purchaseDate: now, expiry: nil)
        product.price = 1200
        XCTAssertEqual(product.purchases.map(\.price).sorted(), [1000, 1200])
        let stats = StatsSummary(products: [product], period: .year, now: now)
        XCTAssertEqual(stats.spend.mainTotal, 2200)
    }

    /// 1.2 (17): убранные типы переезжают в ближайшие, средства не теряются; порядок — по этапам.
    @MainActor
    func testRemovedCategoriesMigrateAndOrderFollowsSteps() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let cases: [(ProductCategory, ProductCategory)] = [
            (.eyeshadowPalette, .eyeshadow), (.bodyCare, .bodyCream), (.bodySPF, .bodyCream),
            (.hairTint, .hairColor), (.hairCare, .leaveInCare), (.hairOil, .leaveInCare),
            (.faceOil, .cream), (.faceScrub, .faceActives)
        ]
        var products: [Product] = []
        for (old, _) in cases {
            let p = Product(name: old.rawValue)
            p.category = old
            context.insert(p); products.append(p)
        }
        let keep = Product(name: "Тушь")
        keep.category = .mascara
        context.insert(keep); products.append(keep)
        try context.save()

        XCTAssertEqual(AppBootstrap.migrateRemovedCategories(products), cases.count)
        for (i, pair) in cases.enumerated() {
            XCTAssertEqual(products[i].category, pair.1, "\(pair.0) → \(pair.1)")
            XCTAssertEqual(products[i].category.group, pair.0.group, "Раздел не меняется")
        }
        XCTAssertEqual(keep.category, .mascara)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Product>()).count, cases.count + 1, "Ни одно средство не потерялось")
        XCTAssertEqual(AppBootstrap.migrateRemovedCategories(products), 0, "Повторный запуск ничего не меняет")

        // В выборе убранных нет, порядок — по этапам.
        func titles(_ g: BeautyGroup, _ a: BeautyArea) -> [String] { ShelfSection(group: g, area: a).categories.map(\.title) }
        XCTAssertEqual(titles(.care, .face), ["Очищение", "Тонер", "Сыворотка", "Активы", "Крем", "Крем для глаз", "SPF", "Маски"])
        XCTAssertEqual(titles(.care, .body), ["Очищение", "Скраб", "Масло", "Крем и лосьон"])
        XCTAssertEqual(titles(.care, .hair), ["Пилинг", "Шампунь", "Маска", "Кондиционер", "Несмываемый уход"])
        XCTAssertEqual(titles(.care, .lips), ["Скраб", "Бальзам", "Масло"])
        XCTAssertEqual(titles(.care, .brows), ["Сыворотка", "Масло"])
        XCTAssertEqual(titles(.makeup, .face).suffix(4), ["Хайлайтер", "Пудра", "Фиксатор макияжа", "Кисти"])
        XCTAssertEqual(titles(.makeup, .eyes), ["База под тени", "Кремовые тени", "Сухие тени", "Карандаш", "Подводка", "Тушь", "Кисти"])
        XCTAssertEqual(titles(.makeup, .lips), ["Карандаш", "Тинт", "Помада", "Блеск", "Масло", "Кисти"])
        XCTAssertEqual(titles(.makeup, .brows), ["Карандаш", "Тушь", "Тени", "Гель", "Кисти"])
        XCTAssertEqual(titles(.makeup, .body), ["Тон для тела", "Хайлайтер для тела", "Блёстки для тела"])
        XCTAssertEqual(titles(.makeup, .hair), ["Краска для волос", "Блёстки и цветной спрей"])
        XCTAssertEqual(BeautyGroup.makeup.areas, [.face, .eyes, .lips, .brows, .body, .hair])
        XCTAssertEqual(BeautyGroup.care.areas, [.face, .body, .hair, .lips, .brows])
    }

    func testMakeupExtraZoneSplits() throws {
        let container = try ModelContainer(for: Product.self, CustomCategory.self, ProductMetric.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let hair = CustomCategory(title: "Мелки для волос", sectionKey: "makeup-extra")
        let body = CustomCategory(title: "Автозагар", sectionKey: "makeup-extra")
        let other = Product(name: "Спрей")
        other.category = .other
        other.otherSectionKey = "makeup-extra"
        context.insert(hair); context.insert(body); context.insert(other)
        AppBootstrap.migrateMakeupZones(context: context)
        XCTAssertEqual(hair.sectionKey, "makeup-hair")
        XCTAssertEqual(body.sectionKey, "makeup-body")
        XCTAssertEqual(other.otherSectionKey, "makeup-body")
    }

    func testBrushMetrics() {
        XCTAssertEqual(MetricCatalog.definitions(for: .faceBrushes).map(\.title),
                       ["Качество ворса", "Растушёвка", "Комфорт", "Плотность набива", "Осыпаемость"])
    }

    func testLastUsedDaysAgoAndPackPrice() {
        let cal = Calendar.current
        let now = Date()
        XCTAssertEqual(BloomFormat.daysAgo(now, now: now), "сегодня")
        XCTAssertEqual(BloomFormat.daysAgo(cal.date(byAdding: .day, value: -1, to: now)!, now: now), "вчера")
        XCTAssertEqual(BloomFormat.daysAgo(cal.date(byAdding: .day, value: -5, to: now)!, now: now), "5 дней назад")
        XCTAssertEqual(BloomFormat.daysAgo(cal.date(byAdding: .day, value: -2, to: now)!, now: now), "2 дня назад")
        let pack = PackRecord(number: 1, start: now, end: now, price: 2390, currencyCode: "RUB")
        XCTAssertEqual(pack.priceText?.replacingOccurrences(of: "\u{00A0}", with: " "), "2 390 ₽")
        XCTAssertNil(PackRecord(number: 2, start: now, end: now).priceText)
    }

    /// QA: после «Купила снова» новая упаковка считается с сегодняшнего дня, а не средним сроком прошлых.
    func testCurrentPackDaysCountFromNewPurchase() {
        let cal = Calendar.current
        let now = Date()
        func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: now)! }
        let product = Product(name: "Маска")
        product.purchaseDate = day(-120)
        product.openingDate = day(-110)
        product.markFinished(at: day(-4))
        XCTAssertEqual(product.packHistory.first?.days, 106, "Прошлая упаковка: от вскрытия до окончания")
        XCTAssertEqual(product.packSummary(now: now), "было 1")

        product.buyAgain(purchaseDate: cal.startOfDay(for: now), expiry: nil)
        XCTAssertEqual(product.currentPackDays(now: now), 0)
        XCTAssertEqual(product.packSummary(now: now), "сейчас 2-я · сегодня")
        XCTAssertEqual(product.averagePackDays, 106)

        // Через 5 дней — 5 дн; после вскрытия на 3-й день — от вскрытия.
        XCTAssertEqual(product.packSummary(now: day(5)), "сейчас 2-я · 5 дн")
        product.openingDate = day(3)
        XCTAssertEqual(product.currentPackDays(now: day(5)), 2)
        // Купила вчера задним числом — 1 день.
        product.openingDate = nil
        product.purchaseDate = day(-1)
        XCTAssertEqual(product.currentPackDays(now: now), 1)
    }

    @MainActor
    func testPackPriceMigrationMovesCardPriceIntoClosedPack() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        // Как в 1.2 (14): упаковка закрыта, но в истории цены нет — цена только на карточке.
        let old = Product(name: "Крем")
        old.price = 890; old.currencyCode = "RUB"
        old.packHistory = [PackRecord(number: 1, start: Date(timeIntervalSince1970: 1_700_000_000), end: .now)]
        // Открытое средство: цена остаётся текущей упаковкой.
        let open = Product(name: "Сыворотка")
        open.price = 1500; open.currencyCode = "RUB"
        context.insert(old); context.insert(open)
        AppBootstrap.migratePackPrices(context: context)
        XCTAssertEqual(old.packHistory.first?.price, 890)
        XCTAssertEqual(old.purchases.count, 1)
        XCTAssertTrue(open.packHistory.isEmpty)
        XCTAssertEqual(open.purchases.first?.price, 1500)
        // Старый JSON истории без полей цены читается.
        let legacy = #"[{"number":1,"start":0,"end":100,"discarded":false}]"#.data(using: .utf8)!
        XCTAssertEqual(try JSONDecoder().decode([PackRecord].self, from: legacy).first?.price, nil)
    }

    func testCustomCategorySymbolDefaultsAndSurvives() {
        let category = CustomCategory(title: "Кушоны", sectionKey: "makeup-face")
        XCTAssertEqual(category.symbol, "")
        category.symbol = "drop"
        XCTAssertEqual(category.symbol, "drop")
    }

    @MainActor
    func testDeleteWithUndoRestoresProduct() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let product = Product(name: "Крем")
        product.brand = "Aesop"; product.isFavorite = true; product.usageLog = [.now]
        context.insert(product)
        try context.save()
        let pending = Lifecycle.delete(product, context: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Product>()).count, 0)
        pending.undo()
        let restored = try context.fetch(FetchDescriptor<Product>())
        XCTAssertEqual(restored.count, 1)
        XCTAssertEqual(restored.first?.brand, "Aesop")
        XCTAssertEqual(restored.first?.isFavorite, true)
        XCTAssertEqual(restored.first?.usageLog.count, 1)
    }

    @MainActor
    func testAnchorMigrationDoesNotRepeatFiredLeadReminder() {
        let now = Date()
        let cal = Calendar.current
        // На полке давно, до срока 5 дней, «за 7 дней» — напоминание уже приходило.
        let fired = Product(name: "Крем")
        fired.createdAt = cal.date(byAdding: .day, value: -60, to: now)!
        fired.expiryDate = cal.date(byAdding: .day, value: 5, to: now)
        fired.reminderLeadDays = 7
        fired.reminderAnchorAt = AppBootstrap.migratedAnchor(for: fired, now: now)
        let next = ExpiryReminders.fireDate(for: fired, now: now)!
        XCTAssertTrue(cal.isDate(next, inSameDayAs: cal.startOfDay(for: fired.expiryDate!)), "Следующее — в день окончания, без повтора")

        // Добавили, когда до срока уже меньше N дней: напоминание ещё не приходило — придёт завтра.
        let late = Product(name: "Сыворотка")
        late.createdAt = cal.date(byAdding: .day, value: -1, to: now)!
        late.expiryDate = cal.date(byAdding: .day, value: 10, to: now)
        late.reminderLeadDays = 30
        late.reminderAnchorAt = AppBootstrap.migratedAnchor(for: late, now: now)
        XCTAssertEqual(late.reminderAnchorAt, now)
    }

    func testStatsMainCurrencyTieIsDeterministicAndExpiredCountsOnlyGoneBySpoilage() {
        let now = Date()
        let usd = Product(name: "A"); usd.price = 10; usd.currencyCode = "USD"; usd.purchaseDate = now
        let eur = Product(name: "B"); eur.price = 10; eur.currencyCode = "EUR"; eur.purchaseDate = now
        // Ничья, валюты устройства среди покупок может не быть — тогда по алфавиту: EUR.
        let main = StatsSummary(products: [usd, eur], period: .month, now: now).spend.mainCurrency
        XCTAssertEqual(main, ["EUR", "USD"].contains(Lifecycle.defaultCurrency) ? Lifecycle.defaultCurrency : "EUR")
        XCTAssertEqual(StatsSummary(products: [eur, usd], period: .month, now: now).spend.mainCurrency, main)

        let tossed = Product(name: "Выбросила"); tossed.markDiscarded(at: now)
        let usedUp = Product(name: "До дна"); usedUp.markFinished(at: now)
        let spoiled = Product(name: "Истёк"); spoiled.expiryDate = now.addingTimeInterval(-86_400)
        spoiled.state = .archived; spoiled.finishedAt = now
        let stats = StatsSummary(products: [tossed, usedUp, spoiled], period: .month, now: now)
        XCTAssertEqual(Set(stats.expiredProducts.map(\.name)), ["Выбросила", "Истёк"])
        XCTAssertEqual(stats.finished, 1)
    }

    func testUnmarkRevertsOpeningMadeByMark() {
        let p = Product(name: "Новый")
        p.markUsed()
        XCTAssertEqual(p.state, .open)
        p.unmarkUsed(on: .now)
        XCTAssertEqual(p.state, .closed)
        XCTAssertNil(p.openingDate)
    }

    func testMetricDirectoryDependsOnCategory() {
        let cleansing = MetricCatalog.definitions(for: .cleanser)
        XCTAssertTrue(cleansing.contains { $0.key == "cleansing" })
        XCTAssertTrue(cleansing.contains { $0.key == "tightness" && $0.lowerIsBetter })

        let foundation = MetricCatalog.definitions(for: .foundation)
        // «Плотность» убрали — дублировала «Покрытие».
        XCTAssertFalse(foundation.contains { $0.key == "density" })
        XCTAssertTrue(foundation.contains { $0.key == "coverage" })
        // Без типа — общий набор, чтобы было что оценить (BUG-16).
        XCTAssertEqual(MetricCatalog.definitions(for: nil).map(\.key).sorted(), ["comfort", "longevity"])
    }

    @MainActor
    func testLegacyProductMigrationPreservesData() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let product = Product(name: "Старый крем", brand: "Nivea")
        product.migrationVersion = 0
        product.state = .purchased
        product.attitude = .favorite
        product.source = .brandPR
        context.insert(product)
        try context.save()

        AppBootstrap.prepare(context: context)

        XCTAssertEqual(product.state, .closed)
        XCTAssertTrue(product.hasCategory)
        XCTAssertTrue(product.isFavorite)
        XCTAssertTrue(product.isBrandGift)
        XCTAssertEqual(product.brandKey, Brand.key(for: "Nivea"))
        XCTAssertEqual(product.migrationVersion, 1)
        let brands = try context.fetch(FetchDescriptor<Brand>())
        XCTAssertTrue(brands.contains { $0.key == Brand.key(for: "Nivea") })
    }

    @MainActor
    func testCustomCategoryMembershipAndDeletion() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let section = CustomSection(title: "Путешествия")
        let category = CustomCategory(title: "Дорожный набор", sectionKey: section.id)
        let product = Product(name: "Мини-крем")
        product.customCategoryID = category.id
        context.insert(section); context.insert(category); context.insert(product)
        try context.save()

        XCTAssertTrue(CustomTaxonomy.product(product, belongsTo: section.id, builtIn: nil, categories: [category]))
        XCTAssertFalse(CustomTaxonomy.product(product, belongsTo: "care-face", builtIn: TaxonomyCatalog.sections[0], categories: [category]))

        CustomTaxonomy.delete(section: section, categories: [category], products: [product], context: context)
        XCTAssertEqual(product.customCategoryID, "")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Product>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CustomCategory>()).count, 0)
    }

    @MainActor
    func testBrandCatalogPruningKeepsCustomAndUsedBrands() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self,
            CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        context.insert(Brand(name: "Zzz Obsolete Reference", isCustom: false))
        context.insert(Brand(name: "Zzz Used Reference", isCustom: false))
        context.insert(Brand(name: "Zzz My Own Brand", isCustom: true))
        context.insert(Product(name: "Cream", brand: "Zzz Used Reference"))
        try context.save()

        AppBootstrap.prepare(context: context)

        let names = Set(try context.fetch(FetchDescriptor<Brand>()).map(\.name))
        XCTAssertFalse(names.contains("Zzz Obsolete Reference"), "неиспользуемый справочный бренд должен исчезнуть")
        XCTAssertTrue(names.contains("Zzz Used Reference"), "бренд с карточкой должен остаться")
        XCTAssertTrue(names.contains("Zzz My Own Brand"), "свой бренд должен остаться")
        XCTAssertTrue(names.contains("CeraVe"), "справочник должен загрузиться")
        XCTAssertFalse(names.contains("ADIDAS"), "бренды не из косметики убраны")
    }

    @MainActor
    func testShareCardRenders() throws {
        let a = Product(name: "Advanced Snail 96", brand: "COSRX"); a.category = .serum
        let b = Product(name: "Hydrating Serum", brand: "CeraVe"); b.category = .serum
        let c = Product(name: "Noni Energy Ampoule", brand: "celimax"); c.category = .serum
        let view = ShareCardView(title: "Мои любимые: сыворотка", subtitle: "Увлажнение", products: [a, b, c])
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.uiImage)
        XCTAssertGreaterThan(image.size.height, image.size.width)
        if let data = image.pngData() {
            try? data.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("20-share-card.png"))
        }
    }

    // MARK: 1.2 (19)

    /// 20.12: поиск по вхождению, но с начала выше; русские названия и транслит.
    func testBrandSearchContainsRankedAndCyrillic() {
        func r(_ name: String, _ q: String) -> Int? { BrandSearch.rank(name: name, query: q) }
        XCTAssertEqual(r("Factology", "fac"), 1)
        XCTAssertEqual(r("ART&FACT", "fac"), 2, "Начало слова")
        XCTAssertEqual(r("AMOREFACE", "fac"), 3, "Вхождение тоже находится")
        XCTAssertNotNil(r("shikstudio", "shik"))
        XCTAssertEqual(r("Factology", "FACTOLOGY"), 0)
        XCTAssertNotNil(r("Clé de Peau Beauté", "cle de"), "Без диакритики")
        XCTAssertNotNil(r("Natura Siberica", "натура"))
        XCTAssertNotNil(r("Belita", "белита"))
        XCTAssertNotNil(r("The Ordinary", "ордин"))
        XCTAssertNotNil(r("Angiopharm", "ангиофарм"))
        XCTAssertNotNil(r("Dear, Klairs", "клэрс"))
        XCTAssertNil(r("Factology", "zzz"))
        let catalog = ["AMOREFACE", "ART&FACT", "Factology", "Natura Siberica", "Natura Bissé", "Angiopharm"].map { Brand(name: $0) }
        XCTAssertEqual(BrandSearch.ranked(catalog, query: "fac").first?.brand.name, "Factology")
        XCTAssertTrue(BrandSearch.ranked(catalog, query: "натура").map(\.brand.name).contains("Natura Siberica"))
        XCTAssertEqual(BrandSearch.ranked(catalog, query: "angio").first?.brand.name, "Angiopharm")
        XCTAssertEqual(BrandSearch.ranked(catalog, query: "ангиофарм").first?.brand.name, "Angiopharm")

        let brands = ["AMOREFACE", "ART&FACT", "Factology", "Fac Lab"].map { Brand(name: $0) }
        let ranked = BrandSearch.ranked(brands, query: "fac").map(\.brand.name)
        XCTAssertEqual(ranked, ["Factology", "Fac Lab", "ART&FACT", "AMOREFACE"], "Популярный Factology выше алфавита")
    }

    func testUsedOnClosedThenUnmarkRestoresClosed() {
        let p = Product(name: "Крем")
        p.state = .closed
        XCTAssertTrue(p.usageWillOpen)
        p.markUsed()
        XCTAssertEqual(p.state, .open)
        XCTAssertNotNil(p.openingDate)
        XCTAssertTrue(p.usedToday)
        p.unmarkUsed(on: .now)
        XCTAssertEqual(p.state, .closed, "Вскрытие от случайной отметки откатывается")
        XCTAssertNil(p.openingDate)
        XCTAssertFalse(p.usedToday)

        // Уже открытое: снятие отметки дату вскрытия не трогает.
        let opened = Product(name: "Тонер")
        opened.state = .open
        let openedAt = Calendar.current.date(byAdding: .day, value: -10, to: .now)!
        opened.openingDate = openedAt
        XCTAssertFalse(opened.usageWillOpen)
        opened.markUsed()
        opened.unmarkUsed(on: .now)
        XCTAssertEqual(opened.state, .open)
        XCTAssertEqual(opened.openingDate, openedAt)
    }

    func testPermanentCareMarkAndBrowsTitle() {
        let p = Product(name: "Тонер")
        p.state = .open
        p.openingDate = .now
        XCTAssertFalse(ProductMark.permanent.isOn(p))
        ProductMark.permanent.toggle(p)
        XCTAssertEqual(p.state, .permanentCare)
        XCTAssertTrue(p.activeMarks.contains(.permanent))
        ProductMark.permanent.toggle(p)
        XCTAssertEqual(p.state, .open)
        XCTAssertEqual(ShelfSection(group: .care, area: .brows).shortTitle, "Брови и ресницы")
        XCTAssertEqual(ShelfSection(group: .makeup, area: .brows).shortTitle, "Брови")
    }

    // MARK: QA run 7

    func testPermanentCareOnUnopenedAsksAndRollsBack() {
        let p = Product(name: "Лосьон")
        p.state = .closed
        // «Не вскрывать»: значок есть, вскрытия нет, средство по-прежнему «Новое».
        p.setPermanent(true, openToday: false)
        XCTAssertEqual(p.state, .permanentCare)
        XCTAssertNil(p.openingDate)
        XCTAssertTrue(p.isUnopened)
        XCTAssertEqual(ShelfPhase(p), .new)
        p.setPermanent(false, openToday: false)
        XCTAssertEqual(p.state, .closed)

        // «Открыть сегодня»: вскрыто; снятие значка откатывает это вскрытие.
        p.setPermanent(true, openToday: true)
        XCTAssertNotNil(p.openingDate)
        XCTAssertEqual(ShelfPhase(p), .open)
        p.setPermanent(false, openToday: false)
        XCTAssertNil(p.openingDate)
        XCTAssertEqual(p.state, .closed)

        // Без вопроса (toggle) — не вскрывает; статус через меню тоже.
        ProductMark.permanent.toggle(p)
        XCTAssertNil(p.openingDate)
        p.changeState(to: .closed)
        p.changeState(to: .permanentCare)
        XCTAssertNil(p.openingDate)

        // Уже вскрытое: снятие значка дату вскрытия не трогает.
        let opened = Product(name: "Тонер")
        let date = Calendar.current.date(byAdding: .day, value: -30, to: .now)!
        opened.state = .open; opened.openingDate = date
        opened.setPermanent(true, openToday: true)
        XCTAssertEqual(opened.openingDate, date)
        opened.setPermanent(false, openToday: false)
        XCTAssertEqual(opened.openingDate, date)
        XCTAssertEqual(opened.state, .open)

        // «Использовала» на постоянном без вскрытия — вскрывает и откатывается при снятии.
        let q = Product(name: "Крем")
        q.setPermanent(true, openToday: false)
        XCTAssertTrue(q.usageWillOpen)
        q.markUsed()
        XCTAssertNotNil(q.openingDate)
        XCTAssertEqual(q.state, .permanentCare)
        q.unmarkUsed(on: .now)
        XCTAssertNil(q.openingDate)
        XCTAssertEqual(q.state, .permanentCare)
    }

    func testBrandSuggestionRankingPutsMineFirst() {
        let names = ["COS", "Cos de Baha", "COS:BCOS", "COS.W", "COSRX", "Cosmed", "Cosnori", "CosRx Clone", "Cosmetea", "Cotton"]
        let brands = names.map { Brand(name: $0) }
        let ranked = BrandSearch.ranked(brands, query: "cos", isMine: { $0.name == "COSRX" }, limit: 8).map(\.brand.name)
        XCTAssertEqual(ranked.count, 8, "До 8 подсказок")
        XCTAssertEqual(ranked.first, "COS", "Точное совпадение первым")
        XCTAssertEqual(ranked[1], "COSRX", "Свой/с полки — сразу за точным")
    }

    func testCurrencySymbolsAndPluralsAndZoneTitles() {
        XCTAssertEqual(Lifecycle.symbol(for: "KZT"), "₸")
        XCTAssertEqual(Lifecycle.money(990, code: "KZT").replacingOccurrences(of: "\u{00A0}", with: " "), "990 ₸")
        XCTAssertEqual(Lifecycle.symbol(for: "RUB"), "₽")
        XCTAssertEqual(BloomFormat.expiredCount(1), "У 1 средства вышел срок")
        XCTAssertEqual(BloomFormat.expiredCount(2), "У 2 средств вышел срок")
        XCTAssertEqual(BloomFormat.expiredCount(21), "У 21 средства вышел срок")
        XCTAssertEqual(ShelfSection(group: .care, area: .brows).inlineTitle, "брови и ресницы")
        XCTAssertEqual(ShelfSection(group: .care, area: .lips).inlineTitle, "уход за губами")
        XCTAssertEqual(ShelfSection(group: .makeup, area: .lips).inlineTitle, "губы")
    }

    func testAttentionSummaryOrderAndTitle() {
        func make(_ name: String, days: Int) -> Product {
            let p = Product(name: name); p.state = .open
            p.expiryDate = Calendar.current.date(byAdding: .day, value: days, to: .now)
            return p
        }
        let list = AttentionSummary.sorted([make("b", days: 20), make("a", days: -40), make("c", days: 3), make("d", days: -2), make("far", days: 90)])
        XCTAssertEqual(list.map(\.name), ["a", "d", "c", "b"], "Давно вышедшие первыми, затем ближайшие")
        XCTAssertEqual(AttentionSummary.title(3).replacingOccurrences(of: "\u{00A0}", with: " "), "Истекает срок у 3 средств")
        XCTAssertEqual(AttentionSummary.title(21).replacingOccurrences(of: "\u{00A0}", with: " "), "Истекает срок у 21 средства")
        XCTAssertEqual(AttentionSummary.title(11).replacingOccurrences(of: "\u{00A0}", with: " "), "Истекает срок у 11 средств")
    }

    func testOpeningBeforePurchaseWarnsSoftly() {
        let now = Date.now
        let earlier = Calendar.current.date(byAdding: .day, value: -5, to: now)!
        XCTAssertNotNil(Lifecycle.openingBeforePurchaseWarning(opening: earlier, purchase: now))
        XCTAssertNil(Lifecycle.openingBeforePurchaseWarning(opening: now, purchase: earlier))
        XCTAssertNil(Lifecycle.openingBeforePurchaseWarning(opening: now, purchase: now))
        XCTAssertNil(Lifecycle.openingBeforePurchaseWarning(opening: nil, purchase: now))
    }

    /// Тема идёт за системной: в Info.plist приложения нет UIUserInterfaceStyle (сборка 20).
    func testAppDoesNotForceLightAppearance() {
        let bundle = Bundle(for: Product.self)
        XCTAssertEqual(bundle.bundleIdentifier, "com.douceur.app")
        XCTAssertNil(bundle.object(forInfoDictionaryKey: "UIUserInterfaceStyle"))
    }

    /// QA run 8: B1 — популярные выше алфавита; B2 — без пробелов и знаков; B4 — «начинается» только по самому названию.
    func testBrandSearchPopularAndPunctuation() throws {
        let url = try XCTUnwrap(Bundle(for: Product.self).url(forResource: "Brands", withExtension: "json"))
        let names = try JSONDecoder().decode([String].self, from: Data(contentsOf: url))
        let catalog = names.map { Brand(name: $0) }
        for required in ["SHIK", "SHIK studio", "Angiopharm", "Factology", "ART&FACT", "Natura Siberica", "Belita",
                         "Librederm", "MIXIT", "Organic Kitchen", "Lamel", "Premium Professional", "Name Skin Care"] {
            XCTAssertTrue(names.contains(required), "\(required) в справочнике")
        }
        let cos = BrandSearch.ranked(catalog, query: "cos", limit: 8).map(\.brand.name)
        XCTAssertEqual(cos.first, "COS", "Точное — первым")
        XCTAssertEqual(cos[1], "COSRX", "Популярный — сразу за точным")
        XCTAssertEqual(BrandSearch.ranked(catalog, query: "fac", limit: 8).first?.brand.name, "Factology")
        XCTAssertEqual(BrandSearch.ranked(catalog, query: "ang", limit: 8).first?.brand.name, "Angiopharm")
        XCTAssertTrue(BrandSearch.ranked(catalog, query: "shik", limit: 8).map(\.brand.name).starts(with: ["SHIK", "SHIK studio"]))

        XCTAssertEqual(BrandSearch.ranked(catalog, query: "art visage", limit: 8).first?.brand.name, "ART-VISAGE")
        XCTAssertEqual(BrandSearch.ranked(catalog, query: "artvisage", limit: 8).first?.brand.name, "ART-VISAGE")
        XCTAssertEqual(BrandSearch.rank(name: "ART&FACT", query: "art fact"), 0)
        XCTAssertEqual(BrandSearch.rank(name: "L'Oréal Paris", query: "loreal"), 1)
        XCTAssertEqual(BrandSearch.rank(name: "Dr.Jart+", query: "dr jart"), 0, "Знаки и пробелы не мешают точному совпадению")

        // B4: по русскому названию и по слову — не «начинается с».
        XCTAssertGreaterThan(BrandSearch.rank(name: "Angiopharm", query: "ангиофарм") ?? 0, 1)
        XCTAssertEqual(BrandSearch.rank(name: "Dear, Klairs", query: "klairs"), 2)
        XCTAssertEqual(BrandSearch.rank(name: "Angiopharm", query: "angio"), 1)
    }

    /// QA run 9, B2: «Открыто → Новое» запоминает дату вскрытия; «Открыто» в тот же день её возвращает.
    func testResetToNewRemembersOpeningDate() {
        let p = Product(name: "Snail")
        let date = Calendar.current.date(byAdding: .day, value: -40, to: .now)!
        p.state = .open; p.openingDate = date
        XCTAssertTrue(p.stateChangeDropsOpening(.closed))
        XCTAssertFalse(p.stateChangeDropsOpening(.open))
        p.changeState(to: .closed)
        XCTAssertNil(p.openingDate)
        XCTAssertEqual(p.openingDateBeforeReset, date)
        p.changeState(to: .open)
        XCTAssertEqual(p.openingDate, date, "Прежняя дата вернулась")
        XCTAssertNil(p.openingDateBeforeReset)
        // Сброс был давно — новое вскрытие ставит сегодня.
        p.changeState(to: .closed)
        p.openingResetAt = Calendar.current.date(byAdding: .day, value: -3, to: .now)
        p.changeState(to: .open)
        XCTAssertTrue(Calendar.current.isDateInToday(p.openingDate!))
    }

    /// QA run 9, B3: снятие отметки не откатывает вскрытие, сделанное вручную.
    func testUnmarkKeepsManualOpening() {
        let p = Product(name: "Barrier Cream")
        p.state = .closed
        p.changeState(to: .open)
        let opened = p.openingDate
        XCTAssertFalse(p.usageWillOpen)
        p.markUsed()
        p.unmarkUsed(on: .now)
        XCTAssertEqual(p.state, .open)
        XCTAssertEqual(p.openingDate, opened)
        // А вскрытие, которое поставила сама отметка, откатывается.
        let q = Product(name: "Toner")
        q.state = .closed
        q.markUsed()
        XCTAssertNotNil(q.openingDate)
        q.unmarkUsed(on: .now)
        XCTAssertNil(q.openingDate)
        XCTAssertEqual(q.state, .closed)
    }

    /// QA run 9, B5/B9: пастельные подложки в тёмной теме — тёмные, а не белые пятна.
    func testSoftTintsHaveDarkVariants() {
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        let light = UITraitCollection(userInterfaceStyle: .light)
        func brightness(_ c: Color, _ t: UITraitCollection) -> CGFloat {
            var b: CGFloat = 0, h: CGFloat = 0, s: CGFloat = 0, a: CGFloat = 0
            UIColor(c).resolvedColor(with: t).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            return b
        }
        for tint in BloomTint.allCases {
            XCTAssertGreaterThan(brightness(tint.soft, light), 0.75, "\(tint) светлая подложка")
            XCTAssertLessThan(brightness(tint.soft, dark), 0.45, "\(tint) тёмная подложка")
            XCTAssertGreaterThan(brightness(tint.ink, dark), 0.6, "\(tint) значок читается в тёмной")
        }
        for palette in [MarkPalette.mint, .aqua, .grey, .rose, .blue, .gold, .lavender] {
            XCTAssertLessThan(brightness(palette.soft, dark), 0.45)
        }
    }

    /// 20.12: «Вернуть на полку» — отмена окончания: прежний статус, даты и остаток, «до дна» откатывается.
    func testReturnToShelfUndoesFinish() {
        let p = Product(name: "Lip Mask")
        let opened = Calendar.current.date(byAdding: .day, value: -60, to: .now)!
        p.state = .permanentCare; p.openingDate = opened; p.remainingPercent = 30
        XCTAssertFalse(p.canReturnToShelf)
        p.markFinished()
        XCTAssertEqual(Lifecycle.usedUpTotal([p]), 1)
        XCTAssertTrue(p.canReturnToShelf)
        let packs = p.packCount
        p.returnToShelf()
        XCTAssertEqual(p.state, .permanentCare)
        XCTAssertEqual(p.openingDate, opened)
        XCTAssertEqual(p.remainingPercent, 30)
        XCTAssertNil(p.finishedAt)
        XCTAssertEqual(p.packCount, packs, "Не новая упаковка")
        XCTAssertEqual(Lifecycle.usedUpTotal([p]), 0, "«До дна» откатилось")
        XCTAssertEqual(p.name, "Lip Mask")

        // «Выбросила» — тоже можно вернуть.
        p.markDiscarded()
        XCTAssertTrue(p.canReturnToShelf)
        p.returnToShelf()
        XCTAssertTrue(p.isOnShelf)
        XCTAssertTrue(p.packHistory.isEmpty)

        // Старые данные без сохранённого статуса: «Открыто» с прежней датой вскрытия.
        let old = Product(name: "Old")
        old.openingDate = opened
        old.state = .refill
        old.finishedAt = .now
        old.returnToShelf()
        XCTAssertEqual(old.state, .open)
        XCTAssertEqual(old.openingDate, opened)
    }

    /// 20.12: валюта новой цены — из настроек или телефона, а не последняя выбранная; оформление.
    func testDefaultCurrencyAndAppearanceSettings() {
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: Lifecycle.currencyKey)
        defer { defaults.set(saved, forKey: Lifecycle.currencyKey); defaults.removeObject(forKey: AppAppearance.key) }
        defaults.set("EUR", forKey: Lifecycle.legacyCurrencyKey)
        defaults.removeObject(forKey: Lifecycle.currencyKey)
        XCTAssertEqual(Lifecycle.defaultCurrency, Locale.current.currency?.identifier ?? "RUB", "Последняя выбранная не подставляется")
        defaults.set("KZT", forKey: Lifecycle.currencyKey)
        XCTAssertEqual(Lifecycle.defaultCurrency, "KZT")
        defaults.removeObject(forKey: Lifecycle.legacyCurrencyKey)

        // Первый запуск записывает «Светлая»; без записи тема следует системе (так у прежних пользователей).
        defaults.removeObject(forKey: AppAppearance.key)
        XCTAssertEqual(AppAppearance.current, .system)
        defaults.set("dark", forKey: AppAppearance.key)
        XCTAssertEqual(AppAppearance.current.interfaceStyle, .dark)
        defaults.set("light", forKey: AppAppearance.key)
        XCTAssertEqual(AppAppearance.current.interfaceStyle, .light)
    }

    // MARK: QA run 10 — «Закончилось»

    /// B1: подарок, привязанный к получению, удаляется; «Отменить» возвращает его вместе со связью.
    @MainActor
    func testDeletingGiftWithShipmentAndUndo() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let shipment = BrandShipment(brandName: "celimax")
        let gift = Product(name: "QA PR Essence")
        gift.isBrandGift = true
        context.insert(shipment); context.insert(gift)
        gift.shipment = shipment
        try context.save()
        let uid = gift.uid

        let pending = Lifecycle.delete(gift, context: context)
        try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<Product>()).count, 0, "Средства нет")
        XCTAssertTrue(shipment.products.isEmpty)

        pending.undo()
        let back = try context.fetch(FetchDescriptor<Product>())
        XCTAssertEqual(back.count, 1)
        XCTAssertEqual(back.first?.uid, uid)
        XCTAssertTrue(back.first?.shipment === shipment, "Связь с получением вернулась")
    }

    /// 30.12: «Закончилось», потом «Выбросить»: средство в архиве, но в «До дна» остаётся; дата окончания прежняя (B7).
    func testDiscardAfterFinishStaysUsedUp() {
        let p = Product(name: "QA PAO Serum")
        p.openingDate = Calendar.current.date(byAdding: .day, value: -100, to: .now)
        p.state = .open
        let finished = Calendar.current.date(byAdding: .day, value: -20, to: .now)!
        p.markFinished(at: finished)
        XCTAssertEqual(Lifecycle.usedUpTotal([p]), 1)
        p.markDiscarded()
        XCTAssertEqual(Lifecycle.usedUpTotal([p]), 1)
        XCTAssertEqual(p.packHistory.first?.discarded, false)
        XCTAssertEqual(p.state, .archived)
        XCTAssertEqual(p.finishedAt, finished, "Дата окончания не перезаписана")
        XCTAssertTrue(p.wasDiscarded)
        XCTAssertEqual(StatsSummary(products: [p], period: .year).expired, 0, "Одно средство не считается дважды")
    }

    /// 30.12: у «Другого» в каждой зоне свои 5 мест, у «Ещё одной такой» цена пустая.
    func testOtherLimitIsPerZoneAndSpareHasNoPrice() {
        func other(_ section: String) -> Product {
            let p = Product(name: "Другое"); p.category = .other; p.hasCategory = true; p.otherSectionKey = section; return p
        }
        let products = (0..<5).map { _ in other("care-face") } + (0..<4).map { _ in other("care-hair") }
        XCTAssertEqual(Lifecycle.fullKeys(products, limit: 5),
                       [Lifecycle.limitKey(category: .other, customCategoryID: "", section: "care-face")])
        let p = Product(name: "Крем"); p.price = 1000
        XCTAssertNil(p.spareCopy().price)
    }

    /// 30.12: отметка за прошедший день попадает в журнал и не отменяет более позднюю.
    func testMarkUsedOnPastDay() {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: -3, to: calendar.startOfDay(for: .now))!
        let p = Product(name: "Тонер")
        p.state = .open
        p.openingDate = calendar.date(byAdding: .day, value: -10, to: .now)
        p.markUsed()
        let last = p.lastUsedAt
        p.markUsed(day)
        XCTAssertTrue(p.wasUsed(on: day))
        XCTAssertEqual(p.lastUsedAt, last)
        p.unmarkUsed(on: day)
        XCTAssertFalse(p.wasUsed(on: day))
        XCTAssertTrue(p.wasUsed(on: .now))
        // Закрытое средство вскрывается отмеченным днём.
        let closed = Product(name: "Крем"); closed.state = .closed
        closed.markUsed(day)
        XCTAssertEqual(closed.openingDate.map { calendar.isDate($0, inSameDayAs: day) }, true)
        // R21-6: отметили ещё более ранний день, вскрытие сдвинулось; сняли его, вернулось на следующий.
        let earlier = calendar.date(byAdding: .day, value: -5, to: day)!
        closed.markUsed(earlier)
        XCTAssertEqual(closed.openingDate, earlier)
        closed.unmarkUsed(on: earlier)
        XCTAssertEqual(closed.openingDate, day)
        XCTAssertEqual(closed.state, .open)
        closed.unmarkUsed(on: day)
        XCTAssertNil(closed.openingDate)
        XCTAssertEqual(closed.state, .closed)
        // Отметка до покупки новой упаковки её не вскрывает.
        closed.renewedAt = calendar.startOfDay(for: .now)
        closed.markUsed(day)
        XCTAssertNil(closed.openingDate)
        XCTAssertTrue(closed.wasUsed(on: day))
    }

    /// R21-2: «Другое» в «Изменить» оставляет средство в его зоне.
    func testHomeSectionKey() {
        let p = Product(name: "Сыворотка"); p.category = .serum; p.hasCategory = true
        XCTAssertEqual(p.homeSectionKey(custom: []), "care-face")
        p.category = .other; p.otherSectionKey = "care-hair"
        XCTAssertEqual(p.homeSectionKey(custom: []), "care-hair")
        let own = CustomCategory(title: "Патчи", sectionKey: "care-eyes")
        p.customCategoryID = own.id
        XCTAssertEqual(p.homeSectionKey(custom: [own]), "care-eyes")
    }

    /// 30.12: первый запуск светлый; выбор и прежние пользователи не меняются.
    func testFirstLaunchIsLight() {
        let name = "first-launch-test"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        AppAppearance.setFirstLaunchDefault(defaults)
        XCTAssertEqual(defaults.string(forKey: AppAppearance.key), "light")
        defaults.set("dark", forKey: AppAppearance.key)
        AppAppearance.setFirstLaunchDefault(defaults)
        XCTAssertEqual(defaults.string(forKey: AppAppearance.key), "dark")
        defaults.removePersistentDomain(forName: name)
        defaults.set(true, forKey: "onboarding-seen")
        AppAppearance.setFirstLaunchDefault(defaults)
        XCTAssertNil(defaults.string(forKey: AppAppearance.key))
        defaults.removePersistentDomain(forName: name)
    }

    /// R19-2: «Подарок» относится только к своей упаковке и не меняет прошлые траты.
    func testGiftFlagBelongsToItsPack() {
        let p = Product(name: "Gift")
        p.state = .open
        p.price = 1290; p.currencyCode = "RUB"; p.isBrandGift = true
        p.markFinished()
        p.buyAgain(purchaseDate: .now, expiry: nil)
        p.price = 1500
        XCTAssertEqual(p.purchases.filter { !$0.isGift }.map(\.price), [1500])
        // Третья упаковка подарена: вторая остаётся покупкой.
        p.markFinished()
        p.buyAgain(purchaseDate: .now, expiry: nil)
        p.price = 900
        p.isBrandGift = true
        XCTAssertEqual(p.purchases.filter { !$0.isGift }.map(\.price), [1500])
        // Признак сняли уже после «Закончилось»: он тоже запоминается за упаковкой.
        p.markFinished()
        p.isBrandGift = false
        p.buyAgain(purchaseDate: .now, expiry: nil)
        p.price = nil
        XCTAssertEqual(p.purchases.filter { !$0.isGift }.map(\.price), [1500, 900])
    }

    /// R19-5: допользованное просроченное средство считается один раз, в «До дна».
    func testUsedUpExpiredIsNotDiscarded() {
        let now = Date()
        let p = Product(name: "До дна")
        p.expiryDate = now.addingTimeInterval(-5 * 86_400)
        p.markFinished(at: now)
        p.state = .archived
        let stats = StatsSummary(products: [p], period: .year, now: now)
        XCTAssertEqual(stats.finished, 1)
        XCTAssertEqual(stats.expired, 0)
    }

    /// R19-3: средство своей категории относится к разделу, в котором её создали.
    @MainActor
    func testOwnCategoryBelongsToItsZone() throws {
        let container = try ModelContainer(for: Product.self, CustomCategory.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let own = CustomCategory(title: "Кушоны", sectionKey: "makeup-face")
        context.insert(own)
        let p = Product(name: "Кушон")
        p.customCategoryID = own.id
        context.insert(p)
        XCTAssertEqual(p.zoneGroup, .makeup)
    }

    /// R19-6: «Отменить» после «Купить снова» возвращает прежнюю упаковку.
    @MainActor
    func testBuyAgainUndoRestoresPack() {
        let p = Product(name: "Крем")
        let opened = Date.now.addingTimeInterval(-30 * 86_400), expiry = Date.now.addingTimeInterval(60 * 86_400)
        p.state = .open
        p.openingDate = opened; p.expiryDate = expiry; p.price = 1000; p.remainingPercent = 40
        p.markFinished()
        p.buyAgainWithUndo(purchaseDate: .now, expiry: nil, price: 1200, currency: "RUB")
        XCTAssertEqual(p.packCount, 2)
        UndoCenter.shared.item?.undo()
        XCTAssertEqual(p.packCount, 1)
        XCTAssertEqual(p.state, .refill)
        XCTAssertEqual(p.price, 1000)
        XCTAssertEqual(p.openingDate, opened)
        XCTAssertEqual(p.expiryDate, expiry)
        p.returnToShelf()
        XCTAssertEqual(p.remainingPercent, 40)
    }

    /// B4: «Купила снова» у подарка снимает «Подарок»; B6: упаковка меньше дня не тянет средний срок.
    func testBuyAgainClearsGiftAndShortPackIgnored() {
        let p = Product(name: "Gift")
        p.isBrandGift = true
        p.state = .open
        p.openingDate = Calendar.current.date(byAdding: .day, value: -60, to: .now)
        p.purchaseDate = p.openingDate
        p.markFinished()
        p.buyAgain(purchaseDate: .now, expiry: nil)
        XCTAssertFalse(p.isBrandGift)
        let average = p.averagePackDays
        XCTAssertNotNil(average)
        // Вторая упаковка закончилась в тот же день.
        p.markFinished()
        XCTAssertEqual(p.averagePackDays, average, "Упаковка меньше дня не учитывается")
    }

    // MARK: Сборка 21

    /// 20.12: «Выбросила» с полки — «выбросила», не «до дна»; «Вернуть на полку» возвращает как было.
    func testDiscardFromShelfAndReturn() {
        let p = Product(name: "Old Cream")
        let opened = Calendar.current.date(byAdding: .day, value: -90, to: .now)!
        p.state = .open; p.openingDate = opened; p.remainingPercent = 40
        p.markDiscarded()
        XCTAssertEqual(p.state, .archived)
        XCTAssertTrue(p.wasDiscarded)
        XCTAssertEqual(Lifecycle.usedUpTotal([p]), 0)
        XCTAssertEqual(p.packHistory.first?.discarded, true)
        p.returnToShelf()
        XCTAssertEqual(p.state, .open)
        XCTAssertEqual(p.openingDate, opened)
        XCTAssertEqual(p.remainingPercent, 40)
        XCTAssertTrue(p.packHistory.isEmpty)
    }

    /// 20.12: «Ещё одна такая» у подарка — без привязки к получению, и копия не вставляется в базу сама.
    @MainActor
    func testSpareCopyOfGiftHasNoShipment() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let shipment = BrandShipment(brandName: "celimax")
        let gift = Product(name: "PR Essence")
        gift.isBrandGift = true
        context.insert(shipment); context.insert(gift)
        gift.shipment = shipment
        try context.save()
        let copy = gift.spareCopy()
        XCTAssertNil(copy.shipment)
        XCTAssertTrue(copy.isBrandGift)
        try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<Product>()).count, 1, "Копия не вставилась сама")
        XCTAssertEqual(shipment.products.count, 1)
    }

    /// Приёмка 20: «меньше дня» не идёт в «До дна»; сегодняшняя отметка остаётся после «Купила снова»;
    /// «Вернуть на полку» без сохранённого остатка не ставит 100 %.
    func testShortPackNotCountedAndUsageKeptAfterBuyAgain() {
        let p = Product(name: "Sample")
        p.state = .open
        p.openingDate = .now
        p.markUsed()
        p.markFinished()
        XCTAssertEqual(Lifecycle.usedUpTotal([p]), 0, "Упаковка меньше дня — не «до дна»")
        p.buyAgain(purchaseDate: .now, expiry: nil)
        XCTAssertNotNil(p.lastUsedAt, "Сегодняшняя отметка осталась")

        let old = Product(name: "Old")
        old.openingDate = Calendar.current.date(byAdding: .day, value: -30, to: .now)
        old.state = .refill
        old.remainingPercent = 35
        old.finishedAt = .now
        old.returnToShelf()
        XCTAssertEqual(old.remainingPercent, 35)
    }

    // MARK: Сборка 22

    /// Заставка: линия загрузки в светлой теме тёмно-серая, не чёрная; в тёмной — прежняя (как текст).
    func testSplashProgressLineColors() {
        let light = UIColor(ProgressLine.fill).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let ink = UIColor(Color.bloomInk).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        XCTAssertNotEqual(light, ink, "Не чёрная")
        var w: CGFloat = 0, a: CGFloat = 0
        light.getWhite(&w, alpha: &a)
        XCTAssertGreaterThan(w, 0.25, "Тёмно-серая")
        let dark = UIColor(ProgressLine.fill).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        let inkDark = UIColor(Color.bloomInk).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        XCTAssertEqual(dark, inkDark, "В тёмной теме — как было")
    }

    // MARK: Сборка 23

    /// Облачко Спуна: хвостик торчит над облачком (к Спуну); пожелания без длинных тире.
    func testSpoonBubbleHasTailAndWishesHaveNoDashes() {
        let rect = CGRect(x: 0, y: 0, width: 240, height: 60)
        let shape = BubbleShape(radius: 18)
        let path = shape.path(in: rect)
        // Верх облачка начинается на высоте хвостика, а путь доходит до самого верха — это хвостик.
        XCTAssertEqual(path.boundingRect.minY, 0, accuracy: 0.5)
        XCTAssertTrue(path.contains(CGPoint(x: rect.maxX - 30, y: 3)), "Хвостик у правого края, под Спуном")
        XCTAssertFalse(path.contains(CGPoint(x: 30, y: 3)), "Слева над облачком пусто")
        for mood in [OrbMood.morning, .day, .evening, .night] {
            XCTAssertEqual(mood.wishes.count, 8)
            for wish in mood.wishes {
                XCTAssertFalse(wish.contains("—"), wish)
                // Эмодзи в конце переносится вместе со словом: перед ним неразрывный пробел.
                if let last = wish.last, last.unicodeScalars.first?.properties.isEmojiPresentation == true
                    || last.unicodeScalars.contains(where: { $0.properties.isEmoji && $0.value > 0x2000 }) {
                    XCTAssertFalse(wish.contains(" " + String(last)), wish)
                    XCTAssertTrue(wish.contains("\u{00A0}" + String(last)), wish)
                }
            }
        }
    }

    /// Kans есть в справочнике и находится по-русски («канс»).
    func testKansInCatalogAndFoundInRussian() throws {
        let url = try XCTUnwrap(Bundle(for: Product.self).url(forResource: "Brands", withExtension: "json")
            ?? Bundle.main.url(forResource: "Brands", withExtension: "json"))
        let names = try JSONDecoder().decode([String].self, from: Data(contentsOf: url))
        XCTAssertTrue(names.contains("Kans"))
        XCTAssertEqual(Set(names.map { Brand.key(for: $0) }).count, names.count, "Без дублей")
        XCTAssertNotNil(BrandSearch.rank(name: "Kans", query: "канс"))
        XCTAssertNotNil(BrandSearch.rank(name: "Kans", query: "kans"))
        XCTAssertFalse(BrandSearch.isPopular("Kans"))
    }

    // MARK: Подсказка типа (R14-3)

    /// R24-6: «Кисть для пудры» — кисть, а не пудра. R24-1: старый объём у кисти не показываем.
    @MainActor
    func testBrushGuessAndNoVolume() {
        XCTAssertEqual(TypeGuess.guess(name: "Кисть для пудры", existing: [])?.category, .faceBrushes)
        XCTAssertEqual(TypeGuess.guess(name: "Кисть для теней", existing: [])?.category, .eyeBrushes)
        XCTAssertEqual(TypeGuess.guess(name: "Рассыпчатая пудра", existing: [])?.category, .powder)
        let brush = Product(name: "Кисть")
        brush.category = .faceBrushes
        brush.volumeValue = 30
        XCTAssertNil(brush.volumeText)
        brush.category = .serum
        XCTAssertNotNil(brush.volumeText)
    }

    func testTypeGuessPrefersKeywordsAndWordStarts() {
        let serum = Product(name: "Advanced Snail 96")
        serum.category = .serum; serum.hasCategory = true
        let ampoule = Product(name: "Noni Energy Ampoule")
        ampoule.category = .serum; ampoule.hasCategory = true
        let shelf = [serum, ampoule]
        func guess(_ name: String) -> ProductCategory? { TypeGuess.guess(name: name, existing: shelf)?.category }
        XCTAssertEqual(guess("Hand Cream"), .bodyCream)
        XCTAssertEqual(guess("Крем для рук"), .bodyCream)
        XCTAssertEqual(guess("Body Oil"), .bodyOil)
        XCTAssertEqual(guess("Масло для тела"), .bodyOil)
        XCTAssertEqual(guess("Блеск для волос"), .hairCare)
        XCTAssertEqual(guess("Тени для бровей"), .browMakeup)
        XCTAssertEqual(guess("Snail Cream"), .cream, "Слово типа важнее похожего средства")
        XCTAssertEqual(guess("Energy Mask"), .mask)
        XCTAssertNil(guess("Растение"), "«тени» внутри слова не считается")
        XCTAssertNil(guess("Cotton Pads"))
        XCTAssertEqual(guess("Glow Serum"), .serum)
        let similar = TypeGuess.guess(name: "Energy Boost", existing: shelf)
        XCTAssertEqual(similar?.category, .serum)
        XCTAssertEqual(similar?.basedOn, ampoule.displayName)
    }

    // MARK: Виджет

    func testWidgetBoardPicksNearestAndCountsDays() {
        let cal = Calendar.current
        let now = cal.date(from: DateComponents(year: 2027, month: 6, day: 15, hour: 23, minute: 30))!
        let day: (Int) -> Date = { cal.date(byAdding: .day, value: $0, to: cal.startOfDay(for: now))! }
        var snapshot = WidgetSnapshot(isPro: true, items: [
            .init(uid: "b", name: "Тонер", brand: "celimax", expiry: day(12)),
            .init(uid: "a", name: "Крем", brand: "COSRX", expiry: day(5)),
        ])
        var board = snapshot.board(now: now)
        XCTAssertEqual(board.hero?.uid, "a")
        XCTAssertEqual(board.hero?.days(now: now), 5, "Считаем по календарным дням, а не по часам")
        XCTAssertEqual(board.rest.map(\.uid), ["b"])
        // На следующий день число уменьшается само, без обновления данных.
        XCTAssertEqual(board.hero?.days(now: day(1)), 4)

        // Есть просроченные: главное – вышедшее последним, как на главной.
        snapshot.items += [.init(uid: "x", name: "Старое", brand: "", expiry: day(-20)),
                           .init(uid: "y", name: "Недавнее", brand: "", expiry: day(-2))]
        board = snapshot.board(now: now)
        XCTAssertEqual(board.hero?.uid, "y")
        XCTAssertEqual(board.hero?.days(now: now), -2)
        XCTAssertEqual(board.rest.map(\.uid), ["x", "a", "b"])
        XCTAssertNil(WidgetSnapshot(isPro: true, items: []).board(now: now).hero)
        XCTAssertEqual([1, 2, 5, 11, 21, 22, 25].map(WidgetSnapshot.daysWord), ["день", "дня", "дней", "дней", "день", "дня", "дней"])
    }

    @MainActor
    func testWidgetSnapshotKeepsActiveProductsWithExpiry() {
        let now = Date()
        let soon = Product(name: "Крем"); soon.expiryDate = Calendar.current.date(byAdding: .day, value: 9, to: now)
        let none = Product(name: "Без срока")
        let gone = Product(name: "Закончилось"); gone.expiryDate = Calendar.current.date(byAdding: .day, value: 3, to: now)
        gone.markFinished(at: now)
        let snapshot = WidgetBridge.snapshot(products: [none, gone, soon], isPro: true, now: now)
        XCTAssertEqual(snapshot.items.map(\.name), ["Крем"])
        XCTAssertTrue(snapshot.isPro)
    }

    // MARK: Копия полки

    func testBackupRoundTripKeepsProductsAndPhotosAndRollsBack() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("backup-test-" + UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let store = root.appendingPathComponent("live/default.store")
        let copy = root.appendingPathComponent("copy")
        try fm.createDirectory(at: store.deletingLastPathComponent(), withIntermediateDirectories: true)
        let open: () throws -> ModelContainer = {
            try ModelContainer(for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self,
                               ProductMetric.self, CustomSection.self, CustomCategory.self, ProductCollection.self,
                               configurations: ModelConfiguration(url: store))
        }
        let names: (ModelContainer) throws -> [String] = { container in
            try ModelContext(container).fetch(FetchDescriptor<Product>()).map(\.name).sorted()
        }
        // Крупное фото, чтобы база положила его отдельным файлом.
        let photo = Data((0..<600_000).map { UInt8($0 % 251) })

        do {
            let container = try open()
            let context = ModelContext(container)
            let cream = Product(name: "Крем"); cream.photoData = photo
            context.insert(cream)
            context.insert(Product(name: "Тонер"))
            try context.save()
            let info = ShelfBackup.Info(date: .now, build: 33, products: 2, device: "Тест")
            try ShelfBackup.make(store: store, to: copy, info: info)
            XCTAssertEqual(ShelfBackup.readInfo(copy)?.products, 2)

            // После копии полка меняется: одно средство удалили, одно добавили.
            context.delete(cream)
            context.insert(Product(name: "Лишнее"))
            try context.save()
            XCTAssertEqual(try names(container), ["Лишнее", "Тонер"])
        }

        // Повреждённая копия (пустой, обрезанный или случайный файл базы) отклоняется до замены полки.
        for (label, damage) in [("пустая", { (_: Data) in Data() }),
                                ("обрезанная", { (d: Data) in d.prefix(d.count / 3) }),
                                ("мусор", { (d: Data) in Data((0..<4096).map { UInt8(($0 * 7) % 256) }) })] as [(String, (Data) -> Data)] {
            let broken = root.appendingPathComponent("broken-" + label)
            try fm.copyItem(at: copy, to: broken)
            let file = broken.appendingPathComponent("shelf.store")
            try damage(try Data(contentsOf: file)).write(to: file)
            XCTAssertThrowsError(try ShelfBackup.stage(from: broken, near: store, currentBuild: 33), label)
            XCTAssertFalse(try ShelfBackup.applyStaged(store: store), label)
            XCTAssertEqual(try names(try open()), ["Лишнее", "Тонер"], label)
        }

        // Копия из более новой сборки не восстанавливается, полка не тронута.
        XCTAssertThrowsError(try ShelfBackup.stage(from: copy, near: store, currentBuild: 32))
        XCTAssertFalse(try ShelfBackup.applyStaged(store: store))

        try ShelfBackup.stage(from: copy, near: store, currentBuild: 33)
        XCTAssertTrue(try ShelfBackup.applyStaged(store: store))
        do {
            let container = try open()
            XCTAssertEqual(try names(container), ["Крем", "Тонер"])
            let cream = try ModelContext(container).fetch(FetchDescriptor<Product>()).first { $0.name == "Крем" }
            XCTAssertEqual(cream?.photoData, photo, "Фото вернулось вместе с полкой")
        }

        // Откат возвращает полку, какой она была перед восстановлением.
        XCTAssertTrue(ShelfBackup.hasUnfinishedRestore(store: store))
        ShelfBackup.rollback(store: store)
        XCTAssertFalse(ShelfBackup.hasUnfinishedRestore(store: store))
        XCTAssertEqual(try names(try open()), ["Лишнее", "Тонер"])

        // Восстановление при открытой базе: файлы не переносятся, прежняя база закрывается без ошибок.
        let live = try open()
        XCTAssertEqual(try names(live), ["Лишнее", "Тонер"])
        try ShelfBackup.stage(from: copy, near: store, currentBuild: 33)
        XCTAssertTrue(try ShelfBackup.applyStaged(store: store))
        let restored = try open()
        XCTAssertEqual(try names(restored), ["Крем", "Тонер"])
        ShelfBackup.confirm(store: store)
        XCTAssertFalse(ShelfBackup.hasUnfinishedRestore(store: store))
        XCTAssertEqual(try ModelContext(restored).fetch(FetchDescriptor<Product>()).first { $0.name == "Крем" }?.photoData, photo)
        _ = live
    }

    /// Без Pro по ссылке из магазина можно взять пять средств, с Pro – сколько угодно.
    func testShopLinkIsFreeFiveTimes() {
        XCTAssertEqual(Lifecycle.shopLinksLeft(used: 0, isPro: false), 5)
        XCTAssertEqual(Lifecycle.shopLinksLeft(used: 4, isPro: false), 1)
        XCTAssertEqual(Lifecycle.shopLinksLeft(used: 5, isPro: false), 0)
        XCTAssertEqual(Lifecycle.shopLinksLeft(used: 9, isPro: false), 0)
        XCTAssertNil(Lifecycle.shopLinksLeft(used: 9, isPro: true))
    }
}
