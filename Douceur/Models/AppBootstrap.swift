import Foundation
import SwiftData

@MainActor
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
                    ensureBrand(name, isCustom: false, context: context, brands: &brandsByKey)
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
                product.brandKey = Brand.key(for: product.brand)
                if !product.brand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ensureBrand(product.brand, isCustom: true, context: context, brands: &brandsByKey)
                }
            }

            for shipment in shipments where !shipment.brandName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ensureBrand(shipment.brandName, isCustom: true, context: context, brands: &brandsByKey)
            }
            try context.save()
        } catch {
            assertionFailure("Не удалось подготовить хранилище: \(error)")
        }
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
