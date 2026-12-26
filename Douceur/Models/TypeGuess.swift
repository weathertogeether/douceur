import Foundation

/// r24: подсказка типа по названию. Сначала похожее средство, которое уже добавляли, затем ключевые слова.
/// Пользователь подтверждает нажатием, сами ничего не выбираем.
enum TypeGuess {
    struct Result {
        let category: ProductCategory
        /// «Как у вашего «Noni Toner»» — если угадали по прошлому средству.
        let basedOn: String?
    }

    /// Порядок важен: сначала узкие слова («lip mask», «eye cream»), потом общие.
    private static let rules: [([String], ProductCategory)] = [
        (["lip sleeping", "lip mask", "lip balm", "бальзам для губ", "lip care"], .lipBalm),
        (["lip oil", "масло для губ"], .lipOil),
        (["lip tint", "тинт"], .lipTint),
        (["lip gloss", "блеск"], .lipGloss),
        (["lipstick", "помад"], .lipstick),
        (["eye cream", "крем для век", "крем вокруг глаз"], .eyeCream),
        (["mascara", "тушь"], .mascara),
        (["eyeliner", "подводк"], .eyeliner),
        (["palette", "палетк"], .eyeshadowPalette),
        (["eyeshadow", "тени"], .eyeshadow),
        (["brow gel", "гель для бровей"], .browGel),
        (["cushion", "кушон", "foundation", "тональн"], .foundation),
        (["concealer", "консилер"], .concealer),
        (["powder", "пудр"], .powder),
        (["blush", "румян"], .blush),
        (["highlighter", "хайлайтер"], .highlighter),
        (["primer", "праймер"], .primer),
        (["shampoo", "шампун"], .shampoo),
        (["conditioner", "кондиционер", "бальзам для волос"], .conditioner),
        (["hair mask", "маска для волос"], .hairMask),
        (["hair oil", "масло для волос"], .hairOil),
        (["body lotion", "body cream", "крем для тела", "лосьон"], .bodyCream),
        (["body scrub", "скраб для тела"], .bodyScrub),
        (["shower", "гель для душа", "body wash"], .bodyCleanser),
        (["serum", "ampoule", "essence", "сыворот", "ампул", "эссенц"], .serum),
        (["toner", "тонер", "тоник", "pad"], .toner),
        (["cleansing", "cleanser", "foam", "пенк", "умыва", "гидрофильн"], .cleanser),
        (["sunscreen", "sun ", "spf", "солнцезащит"], .spf),
        (["mask", "маск"], .mask),
        (["oil", "масло"], .faceOil),
        (["peeling", "scrub", "пилинг", "скраб"], .faceScrub),
        (["cream", "крем", "moistur"], .cream),
    ]

    static func guess(name: String, existing: [Product]) -> Result? {
        let text = " " + name.lowercased() + " "
        guard name.trimmingCharacters(in: .whitespaces).count >= 3 else { return nil }
        // Похожее уже было: совпадает слово длиннее 4 букв, кроме общих.
        // Слова типа («ampoule», «essence») не считаем совпадением: их ловят правила ниже.
        let common = Set(rules.flatMap(\.0).flatMap { $0.split(separator: " ").map(String.init) })
            .union(["cream", "serum", "toner", "крем", "маска", "mask", "сыворотка", "water", "вода"])
        let words = Set(text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count > 4 && !common.contains($0) })
        if let match = existing.first(where: { p in
            p.hasCategory && p.category != .other &&
            !words.isDisjoint(with: p.name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
        }) {
            return Result(category: match.category, basedOn: match.displayName)
        }
        for (keys, category) in rules where keys.contains(where: { text.contains($0) }) {
            return Result(category: category, basedOn: nil)
        }
        return nil
    }
}
