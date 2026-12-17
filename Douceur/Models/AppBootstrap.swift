import Foundation
import SwiftData

/// Не привязан к главному потоку: при запуске работает на фоновом ModelContext,
/// чтобы заставка не замирала (BUG-24).
enum AppBootstrap {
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
                pruneObsoleteBrands(catalog: names, products: products, shipments: shipments, context: context, brands: &brandsByKey)
            }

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
        } catch {
            assertionFailure("Не удалось подготовить хранилище: \(error)")
        }
    }

    private static let travelMigrationKey = "migration-travel-flag-v1"

    /// Свои подкатегории из прежних разделов «Макияж для тела / волос» переезжают в «Тело и волосы» косметички.
    static func migrateMakeupZones(context: ModelContext) {
        let old = ["makeup-body", "makeup-hair"]
        let newKey = ShelfSection(group: .makeup, area: .extra).id
        let categories = (try? context.fetch(FetchDescriptor<CustomCategory>())) ?? []
        var changed = false
        for category in categories where old.contains(category.sectionKey) {
            category.sectionKey = newKey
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
            Brand.key(for: $0.title) == Brand.key(for: "Путешествия") || Brand.key(for: $0.title) == Brand.key(for: "Путешествие")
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
