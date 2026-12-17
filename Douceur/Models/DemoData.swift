import Foundation
import SwiftData

/// Демо-данные для скриншотов и макетов. Включаются только флагом запуска `-demo-data`.
@MainActor
enum DemoData {
    static var isEnabled: Bool { ProcessInfo.processInfo.arguments.contains("-demo-data") }

    static func seed(context: ModelContext) {
        guard isEnabled, (try? context.fetchCount(FetchDescriptor<Product>())) == 0 else { return }

        let travel = CustomSection(title: "Путешествия", symbol: "suitcase")
        let kit = CustomCategory(title: "Дорожный набор", sectionKey: travel.id)
        let minis = CustomCategory(title: "Миниатюры", sectionKey: travel.id)
        let faceExtra = CustomCategory(title: "Корейский уход", sectionKey: "care-face")
        [travel].forEach(context.insert)
        [kit, minis, faceExtra].forEach(context.insert)

        func add(_ name: String, _ brand: String, _ category: ProductCategory, state: ProductState = .open,
                 favorite: Bool = false, gift: Bool = false, review: Bool = false, custom: CustomCategory? = nil,
                 metrics: [String: Int] = [:], place: String = "", daysAgo: Int = 30,
                 rating: Int = 0, expiresIn: Int? = nil) {
            let product = Product(name: name, brand: brand)
            product.category = category
            product.hasCategory = true
            product.changeState(to: state)
            product.isFavorite = favorite
            product.isBrandGift = gift
            product.needsReview = review
            product.storageLocation = place
            product.customCategoryID = custom?.id ?? ""
            product.rating = rating
            if let expiresIn { product.expiryDate = Calendar.current.date(byAdding: .day, value: expiresIn, to: .now) }
            product.createdAt = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
            context.insert(product)
            for (key, value) in metrics {
                context.insert(ProductMetric(key: key, value: value, product: product))
            }
        }

        add("Noni Energy Ampoule", "celimax", .serum, state: .testing, favorite: true, gift: true, review: true,
            metrics: ["hydration": 4, "nourishment": 3, "comfort": 5], place: "Ванная · верхняя полка", daysAgo: 2, rating: 5, expiresIn: 150)
        add("Noni Toner", "celimax", .toner, state: .permanentCare, favorite: true, metrics: ["hydration": 4, "comfort": 4], daysAgo: 40)
        add("Advanced Snail 96", "COSRX", .serum, metrics: ["hydration": 5, "nourishment": 4, "comfort": 4], daysAgo: 60, rating: 5, expiresIn: 12)
        add("Hydrating Serum", "CeraVe", .serum, metrics: ["hydration": 4, "nourishment": 3, "comfort": 4], daysAgo: 50, rating: 4, expiresIn: 24)
        add("Barrier Cream", "Aesop", .cream, state: .closed, daysAgo: 20, rating: 4, expiresIn: 300)
        add("Mini Cleanser", "CeraVe", .cleanser, state: .archived, daysAgo: 200, rating: 4)
        add("Rose Toner", "Aesop", .toner, state: .archived, daysAgo: 240, rating: 3)
        add("Gentle Cleanser", "CeraVe", .cleanser, favorite: true, daysAgo: 90)
        add("Sun Fluid SPF 50", "Beauty of Joseon", .spf, daysAgo: 15)
        add("Soft Pinch Blush", "rhode", .blush, favorite: true, daysAgo: 45)
        add("Lip Peptide", "rhode", .lipGloss, daysAgo: 70)
        add("Shampoo Repair", "Dior", .shampoo, daysAgo: 100, expiresIn: 5)
        add("Мини-крем для рук", "Aesop", .bodyCream, custom: kit, daysAgo: 3)
        add("Дорожный тонер", "celimax", .toner, custom: kit, daysAgo: 4)
        add("Мини-сыворотка", "COSRX", .serum, custom: minis, daysAgo: 5)
        add("Pore Essence", "COSRX", .serum, custom: faceExtra, daysAgo: 12)
        try? context.save()
    }
}
