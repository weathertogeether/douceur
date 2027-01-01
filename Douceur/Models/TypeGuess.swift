import Foundation

/// r24: подсказка типа по названию. Сначала ключевые слова, затем похожее средство, которое уже добавляли.
/// Пользователь подтверждает нажатием, сами ничего не выбираем.
enum TypeGuess {
    struct Result {
        let category: ProductCategory
        /// «Как у вашего «Noni Toner»» — если угадали по прошлому средству.
        let basedOn: String?
    }

    /// Порядок важен: сначала узкие слова («lip mask», «eye cream»), потом общие.
    private static let rules: [([String], ProductCategory)] = [
        // «Кисть для пудры» — кисть, а не пудра (R24-6).
        (["кисть для губ", "lip brush"], .lipBrushes),
        (["кисть для бровей", "brow brush"], .browBrushes),
        (["кисть для теней", "кисть для глаз", "eye brush", "eyeshadow brush"], .eyeBrushes),
        (["кисть", "кисти", "makeup brush", "powder brush", "blush brush", "foundation brush"], .faceBrushes),
        (["hand cream", "крем для рук", "foot cream", "крем для ног"], .bodyCream),
        (["body oil", "масло для тела"], .bodyOil),
        (["тени для бровей", "карандаш для бровей", "brow pencil", "brow powder", "brow pomade"], .browMakeup),
        (["блеск для волос", "спрей для волос", "сыворотка для волос", "hair serum", "hair spray", "hair mist"], .hairCare),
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
        (["toner", "тонер", "тоник", "toner pad", "пэды"], .toner),
        (["cleansing", "cleanser", "foam", "пенк", "умыва", "гидрофильн"], .cleanser),
        (["sunscreen", "sun ", "spf", "солнцезащит"], .spf),
        (["mask", "маск"], .mask),
        (["oil", "масло"], .faceOil),
        (["peeling", "scrub", "пилинг", "скраб"], .faceScrub),
        (["cream", "крем", "moistur"], .cream),
    ]

    static func guess(name: String, existing: [Product]) -> Result? {
        guard name.trimmingCharacters(in: .whitespaces).count >= 3 else { return nil }
        let tokens = name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let text = " " + tokens.joined(separator: " ") + " "
        // Сначала ключевые слова. Ключ должен стоять в начале слова: «тени» не срабатывает на «Растение».
        for (keys, category) in rules where keys.contains(where: { text.contains(" " + $0) }) {
            return Result(category: category, basedOn: nil)
        }
        // Слов типа в названии нет: смотрим на похожее средство, которое уже добавляли
        // (совпадает слово длиннее 4 букв, кроме общих).
        let common: Set<String> = ["cream", "serum", "toner", L("крем"), L("маска"), "mask", L("сыворотка"), "water", L("вода")]
        let words = Set(tokens.filter { $0.count > 4 && !common.contains($0) })
        if let match = existing.first(where: { p in
            p.hasCategory && p.category != .other &&
            !words.isDisjoint(with: p.name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
        }) {
            return Result(category: match.category, basedOn: match.displayName)
        }
        return nil
    }
}
