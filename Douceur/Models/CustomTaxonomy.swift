import Foundation
import SwiftData

/// Собственный раздел пользователя (рядом со встроенными «Уход для лица» и т. д.).
@Model
final class CustomSection {
    var id: String = UUID().uuidString
    var title: String = ""
    var symbol: String = "folder"
    var createdAt: Date = Date.now

    init(title: String, symbol: String = "folder") {
        self.title = title
        self.symbol = symbol
    }
}

/// Собственная подкатегория. `sectionKey` — id встроенного раздела (`care-face`)
/// или `id` собственного раздела.
@Model
final class CustomCategory {
    var id: String = UUID().uuidString
    var title: String = ""
    var sectionKey: String = ""
    var createdAt: Date = Date.now

    init(title: String, sectionKey: String) {
        self.title = title
        self.sectionKey = sectionKey
    }
}

enum CustomTaxonomy {
    static let symbols = [
        "folder", "heart", "star", "sparkles", "leaf", "drop", "sun.max", "moon",
        "suitcase", "gift", "flame", "cross.case"
    ]

    static func clean(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Принадлежит ли средство разделу с ключом `key` (встроенному или своему).
    static func product(_ product: Product, belongsTo key: String, builtIn: ShelfSection?, categories: [CustomCategory]) -> Bool {
        if !product.customCategoryID.isEmpty {
            return categories.first { $0.id == product.customCategoryID }?.sectionKey == key
        }
        guard let builtIn else { return false }
        return product.category.group == builtIn.group && product.category.area == builtIn.area
    }

    static func delete(section: CustomSection, categories: [CustomCategory], products: [Product], context: ModelContext) {
        for category in categories where category.sectionKey == section.id {
            delete(category: category, products: products, context: context)
        }
        context.delete(section)
        try? context.save()
    }

    static func delete(category: CustomCategory, products: [Product], context: ModelContext) {
        for product in products where product.customCategoryID == category.id {
            product.customCategoryID = ""
        }
        context.delete(category)
        try? context.save()
    }
}
