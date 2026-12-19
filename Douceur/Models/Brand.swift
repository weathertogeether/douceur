import Foundation
import SwiftData

@Model
final class Brand {
    @Attribute(.unique) var key: String = ""
    var name: String = ""
    var isCustom: Bool = false
    var isFavorite: Bool = false
    var createdAt: Date = Date.now

    init(name: String, isCustom: Bool = false) {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = cleanedName
        self.key = Self.key(for: cleanedName)
        self.isCustom = isCustom
    }

    /// Подсказки при вводе бренда — только по началу названия (1.2 (19)): «fac» → Factology, не ART&FACT.
    /// Без учёта регистра и диакритики.
    static func suggestionMatches(_ brandKey: String, query: String) -> Bool {
        !query.isEmpty && brandKey.hasPrefix(query)
    }

    static func key(for name: String) -> String {
        name
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "ru_RU"))
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}

/// Любимые бренды. Временный бренд (не из базы) при первом сердечке сохраняется.
@MainActor
enum BrandFavorites {
    static func toggle(_ brand: Brand, context: ModelContext) {
        let target: Brand
        if brand.modelContext != nil {
            target = brand
        } else {
            let key = brand.key
            let existing = try? context.fetch(FetchDescriptor<Brand>(predicate: #Predicate { $0.key == key })).first
            if let existing {
                target = existing
            } else {
                context.insert(brand)
                target = brand
            }
        }
        target.isFavorite.toggle()
        try? context.save()
    }
}
