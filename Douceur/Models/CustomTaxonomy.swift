import Foundation
import SwiftData

/// Собственный раздел пользователя (рядом со встроенными «Уход для лица» и т. д.).
@Model
final class CustomSection {
    var id: String = UUID().uuidString
    var title: String = ""
    var symbol: String = "sparkles"
    var createdAt: Date = Date.now

    init(title: String, symbol: String = "sparkles") {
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
    /// r14: значок своей категории из набора `CategoryIcons` (пусто — «sparkles»; папки больше нет).
    var symbol: String = ""
    var createdAt: Date = Date.now
    /// Живёт внутри зоны («Лицо», «Волосы») рядом с типами. `false`: стоит на полке в одном ряду с зонами.
    var insideZone: Bool = false

    init(title: String, sectionKey: String, insideZone: Bool = false) {
        self.title = title
        self.sectionKey = sectionKey
        self.insideZone = insideZone
    }
}

enum CustomTaxonomy {
    static var symbols: [String] { CategoryIcons.all.map(\.symbol) }

    static func clean(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// QA V3–V5: длина имени своей категории.
    static let maxTitleLength = 24

    /// Имя уже занято в этом разделе: своей категорией или встроенным типом (без учёта регистра).
    static func isDuplicate(_ title: String, sectionKey: String, categories: [CustomCategory], excluding: CustomCategory? = nil) -> Bool {
        let key = clean(title).lowercased()
        guard !key.isEmpty else { return false }
        if categories.contains(where: { $0.sectionKey == sectionKey && $0.id != excluding?.id && clean($0.title).lowercased() == key }) {
            return true
        }
        let builtIn = TaxonomyCatalog.section(id: sectionKey)?.categories ?? []
        return builtIn.contains { $0.title.lowercased() == key }
    }

    /// Принадлежит ли средство разделу с ключом `key` (встроенному или своему).
    static func product(_ product: Product, belongsTo key: String, builtIn: ShelfSection?, categories: [CustomCategory]) -> Bool {
        if !product.customCategoryID.isEmpty {
            return categories.first { $0.id == product.customCategoryID }?.sectionKey == key
        }
        // «Другое», выбранное в зоне, остаётся в этой зоне (QA run-3).
        if product.category == .other, !product.otherSectionKey.isEmpty {
            return product.otherSectionKey == key
        }
        guard let builtIn else { return false }
        return product.category.group == builtIn.group && product.category.area == builtIn.area
    }

    static func delete(section: CustomSection, categories: [CustomCategory], products: [Product], context: ModelContext) {
        for category in categories where category.sectionKey == section.id {
            delete(category: category, products: products, context: context)
        }
        // Раздел удалён целиком — его средства уходят в общее «Другое», без потери данных.
        for product in products where product.otherSectionKey == section.id { product.otherSectionKey = "" }
        context.delete(section)
        try? context.save()
    }

    /// Удалить свою категорию с плашкой «Отменить» (QA run 10): «Отменить» возвращает категорию
    /// с тем же id, названием и значком, а средства — обратно в неё.
    @MainActor
    static func deleteWithUndo(category: CustomCategory, products: [Product], context: ModelContext) {
        struct Moved { let product: Product; let category: ProductCategory; let hasCategory: Bool; let otherKey: String }
        let moved = products.filter { $0.customCategoryID == category.id }
            .map { Moved(product: $0, category: $0.category, hasCategory: $0.hasCategory, otherKey: $0.otherSectionKey) }
        let id = category.id, title = category.title, section = category.sectionKey
        let symbol = category.symbol, created = category.createdAt, inside = category.insideZone
        delete(category: category, products: products, context: context)
        UndoCenter.shared.offer(L("Категория «\(title)» удалена")) {
            let restored = CustomCategory(title: title, sectionKey: section, insideZone: inside)
            restored.id = id
            restored.symbol = symbol
            restored.createdAt = created
            context.insert(restored)
            for m in moved where m.product.modelContext != nil {
                m.product.customCategoryID = id
                m.product.category = m.category
                m.product.hasCategory = m.hasCategory
                m.product.otherSectionKey = m.otherKey
            }
            try? context.save()
        }
    }

    static func delete(category: CustomCategory, products: [Product], context: ModelContext) {
        // Средства своей категории остаются в родительском разделе (как «Другое» этого раздела).
        for product in products where product.customCategoryID == category.id {
            product.customCategoryID = ""
            if !product.hasCategory || product.category == .other {
                product.category = .other
                product.hasCategory = true
                product.otherSectionKey = category.sectionKey
            }
        }
        context.delete(category)
        try? context.save()
    }
}
