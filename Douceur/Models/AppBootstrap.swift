import Foundation
import SwiftData

/// Не привязан к главному потоку: при запуске работает на фоновом ModelContext,
/// чтобы заставка не замирала (BUG-24).
enum AppBootstrap {
    /// Убранные в 1.2 (17) типы → замены (`ProductCategory.replacement`). Повторный запуск ничего не меняет.
    @discardableResult
    static func migrateRemovedCategories(_ products: [Product]) -> Int {
        var moved = 0
        for product in products {
            if let target = product.category.replacement {
                product.category = target
                moved += 1
            }
        }
        return moved
    }

    static func prepare(context: ModelContext) {
        do {
            let products = try context.fetch(FetchDescriptor<Product>())
            let shipments = try context.fetch(FetchDescriptor<BrandShipment>())
            let existingBrands = try context.fetch(FetchDescriptor<Brand>())
            var brandsByKey = Dictionary(uniqueKeysWithValues: existingBrands.map { ($0.key, $0) })

            if let url = Bundle.main.url(forResource: "Brands", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let names = try? JSONDecoder().decode([String].self, from: data) {
                for name in names {
                    let brand = ensureBrand(name, isCustom: false, context: context, brands: &brandsByKey)
                    // Справочник уточнил написание (celimax, Aesop) — обновляем старую запись.
                    if let brand, !brand.isCustom, brand.name != name { brand.name = name }
                }
                syncBrandNames(catalog: names, products: products, shipments: shipments)
                pruneObsoleteBrands(catalog: names, products: products, shipments: shipments, context: context, brands: &brandsByKey)
            }

            // 1.2 (17): убранные типы переезжают в ближайшие (Палетка теней → Сухие тени и т. д.).
            migrateRemovedCategories(products)

            for product in products {
                if product.migrationVersion < 1 {
                    product.hasCategory = true
                    product.state = product.state.modernized
                    if product.openingDate != nil && product.state == .closed {
                        product.state = .open
                    }
                    switch product.attitude {
                    case .favorite:
                        product.isFavorite = true
                        product.attitude = .undecided
                    case .staple:
                        product.state = .permanentCare
                        product.attitude = .undecided
                    case .notSuitable:
                        product.isDisliked = true
                        product.attitude = .undecided
                    default:
                        break
                    }
                    if product.source == .brandPR { product.isBrandGift = true }
                    product.migrationVersion = 1
                }
                if product.uid.isEmpty { product.uid = UUID().uuidString }
                product.brandKey = Brand.key(for: product.brand)
                if !product.brand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ensureBrand(product.brand, isCustom: true, context: context, brands: &brandsByKey)
                }
            }

            for shipment in shipments where !shipment.brandName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ensureBrand(shipment.brandName, isCustom: true, context: context, brands: &brandsByKey)
            }
            try context.save()
            migrateMakeupZones(context: context)
            if !UserDefaults.standard.bool(forKey: travelMigrationKey) {
                migrateTravelSection(context: context)
                UserDefaults.standard.set(true, forKey: travelMigrationKey)
            }
            if !UserDefaults.standard.bool(forKey: packPriceMigrationKey) {
                migratePackPrices(context: context)
                UserDefaults.standard.set(true, forKey: packPriceMigrationKey)
            }
            if !UserDefaults.standard.bool(forKey: reminderAnchorMigrationKey) {
                migrateReminderAnchor(context: context)
                UserDefaults.standard.set(true, forKey: reminderAnchorMigrationKey)
            }
            if !UserDefaults.standard.bool(forKey: usageLogMigrationKey) {
                migrateUsageLog(context: context)
                UserDefaults.standard.set(true, forKey: usageLogMigrationKey)
            }
        } catch {
            assertionFailure("Не удалось подготовить хранилище: \(error)")
        }
    }

    private static let travelMigrationKey = "migration-travel-flag-v1"
    private static let usageLogMigrationKey = "migration-usage-log-v1"
    private static let reminderAnchorMigrationKey = "migration-reminder-anchor-v1"
    private static let packPriceMigrationKey = "migration-pack-price-v1"

    /// 1.2 (15): цена хранится по каждой упаковке. У средств из прошлых версий цена есть только на карточке —
    /// она становится записью той упаковки, к которой относится: закрытой текущей (если она уже в истории)
    /// или остаётся текущей упаковкой (`purchases`). Один раз.
    static func migratePackPrices(context: ModelContext) {
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        for product in products {
            guard let price = product.price, price > 0 else { continue }
            var history = product.packHistory
            guard let i = history.firstIndex(where: { $0.number == product.packCount }), history[i].price == nil else { continue }
            history[i].price = price
            history[i].currencyCode = product.currencyCode.isEmpty ? nil : product.currencyCode
            history[i].purchaseDate = product.purchaseDate
            product.packHistory = history
        }
        try? context.save()
    }

    /// QA N3: у старых средств якоря напоминания нет — ставим «сейчас», чтобы «за N дней», которое уже прошло,
    /// пришло завтра, а не в день окончания. Один раз.
    static func migrateReminderAnchor(context: ModelContext, now: Date = .now) {
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        for product in products where product.reminderAnchorAt == nil {
            product.reminderAnchorAt = migratedAnchor(for: product, now: now)
        }
        try? context.save()
    }

    /// QA V12: если «за N дней» уже наступило, пока средство было на полке, — напоминание по нему уже приходило.
    /// Тогда якорь ставим на двое суток назад: порог считается отработанным, повтора «завтра» не будет,
    /// следующее придёт по своему графику (в день окончания). Иначе — «сейчас» (как в N3).
    static func migratedAnchor(for product: Product, now: Date = .now) -> Date {
        let calendar = Calendar.current
        guard let expiry = product.effectiveExpiry,
              let leadDay = calendar.date(byAdding: .day, value: -max(product.reminderLeadDays, 0),
                                          to: calendar.startOfDay(for: expiry)),
              let leadFire = calendar.date(bySettingHour: min(max(product.reminderHour, 0), 23), minute: 0, second: 0, of: leadDay)
        else { return now }
        let onShelfSince = max(product.createdAt, product.renewedAt ?? .distantPast)
        if leadFire < now, leadFire >= onShelfSince {
            return calendar.date(byAdding: .day, value: -2, to: now) ?? now
        }
        return now
    }

    /// Календарь: у записей до 1.2 (13) журнала нет — переносим последний день «Использовала» (один раз, без дублей).
    static func migrateUsageLog(context: ModelContext) {
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        for product in products where product.usageLog.isEmpty {
            if let last = product.lastUsedAt { product.usageLog = [Calendar.current.startOfDay(for: last)] }
        }
        try? context.save()
    }

    /// Зона «Тело и волосы» косметички разделена на «Тело» и «Волосы» (30.12).
    /// Свои категории и «Другое» из неё переезжают: со словом «волос» в названии в «Волосы», остальные в «Тело».
    static func migrateMakeupZones(context: ModelContext) {
        let old = "makeup-extra"
        let body = ShelfSection(group: .makeup, area: .body).id
        let hair = ShelfSection(group: .makeup, area: .hair).id
        func target(_ title: String) -> String { title.lowercased().contains("волос") ? hair : body }
        let categories = (try? context.fetch(FetchDescriptor<CustomCategory>())) ?? []
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        var changed = false
        for category in categories where category.sectionKey == old {
            category.sectionKey = target(category.title)
            changed = true
        }
        for product in products where product.otherSectionKey == old {
            product.otherSectionKey = target(product.name)
            changed = true
        }
        if changed { try? context.save() }
    }

    /// «Путешествия» теперь отметка «Беру в поездки», а не раздел.
    /// Средства из своего раздела «Путешествия» получают отметку и возвращаются в свой встроенный тип,
    /// подкатегории раздела и сам опустевший раздел удаляются. Другие свои разделы не трогаем.
    static func migrateTravelSection(context: ModelContext) {
        let sections = (try? context.fetch(FetchDescriptor<CustomSection>())) ?? []
        let travelSections = sections.filter {
            Brand.key(for: $0.title) == Brand.key(for: L("Путешествия")) || Brand.key(for: $0.title) == Brand.key(for: L("Путешествие"))
        }
        guard !travelSections.isEmpty else { return }
        let categories = (try? context.fetch(FetchDescriptor<CustomCategory>())) ?? []
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        for section in travelSections {
            let sectionCategories = categories.filter { $0.sectionKey == section.id }
            let ids = Set(sectionCategories.map(\.id))
            for product in products where ids.contains(product.customCategoryID) {
                product.isTravel = true
                product.customCategoryID = ""
                // Тип был выбран только своей подкатегорией — тогда средство попадёт в «Другое».
                if product.category == .other { product.hasCategory = false }
            }
            sectionCategories.forEach(context.delete)
            context.delete(section)
        }
        try? context.save()
    }

    /// Убирает из базы бренды, которые убрали из справочника. Не трогает:
    /// свои бренды (isCustom), бренды с карточками и бренды с поставками.
    /// Слитые записи справочника: старое написание → оставшаяся запись (QA V8).
    static let mergedBrands: [String: String] = ["ART&FACT.": "ART&FACT"]

    /// QA V8/V13: у средств и поставок — то же написание бренда, что в справочнике
    /// (BOTAVIKOS → Botavikos, ART&FACT. → ART&FACT). Свои бренды, которых нет в справочнике, не трогаем.
    static func syncBrandNames(catalog: [String], products: [Product], shipments: [BrandShipment]) {
        var byKey: [String: String] = [:]
        for name in catalog { byKey[Brand.key(for: name)] = name }
        for (old, new) in mergedBrands { byKey[Brand.key(for: old)] = new }
        for product in products {
            if let name = byKey[Brand.key(for: product.brand)], name != product.brand {
                product.brand = name
                product.brandKey = Brand.key(for: name)
            }
        }
        for shipment in shipments {
            if let name = byKey[Brand.key(for: shipment.brandName)], name != shipment.brandName { shipment.brandName = name }
        }
    }

    private static func pruneObsoleteBrands(
        catalog: [String],
        products: [Product],
        shipments: [BrandShipment],
        context: ModelContext,
        brands: inout [String: Brand]
    ) {
        let catalogKeys = Set(catalog.map { Brand.key(for: $0) })
        let usedKeys = Set(products.map { Brand.key(for: $0.brand) })
            .union(shipments.map { Brand.key(for: $0.brandName) })
        for (key, brand) in brands where !brand.isCustom && !catalogKeys.contains(key) && !usedKeys.contains(key) {
            context.delete(brand)
            brands[key] = nil
        }
    }

    @discardableResult
    static func ensureBrand(
        _ name: String,
        isCustom: Bool,
        context: ModelContext,
        brands: inout [String: Brand]
    ) -> Brand? {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Brand.key(for: cleanedName)
        guard !key.isEmpty else { return nil }
        if let existing = brands[key] { return existing }
        let brand = Brand(name: cleanedName, isCustom: isCustom)
        context.insert(brand)
        brands[key] = brand
        return brand
    }
}
