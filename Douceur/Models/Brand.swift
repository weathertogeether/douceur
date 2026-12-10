import Foundation
import SwiftData

@Model
final class Brand {
    @Attribute(.unique) var key: String = ""
    var name: String = ""
    var isCustom: Bool = false
    var createdAt: Date = Date.now

    init(name: String, isCustom: Bool = false) {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = cleanedName
        self.key = Self.key(for: cleanedName)
        self.isCustom = isCustom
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
