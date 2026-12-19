import Foundation

/// Поиск брендов (решение основательницы 20.12): по вхождению — бренды переименовываются
/// (shik → shikstudio), но совпадения с начала выше. Плюс русские названия как синонимы.
enum BrandSearch {
    /// Насколько хорошо бренд подходит: 0 — точно, 1 — с начала названия, 2 — с начала любого слова,
    /// 3 — где-то внутри; nil — не подходит.
    static func rank(name: String, query rawQuery: String) -> Int? {
        let query = Brand.key(for: rawQuery)
        guard !query.isEmpty else { return nil }
        let candidates = [Brand.key(for: name)] + (synonyms[Brand.key(for: name)] ?? []).map { Brand.key(for: $0) }
        var best: Int?
        for c in candidates {
            guard let r = rank(candidate: c, query: query) else { continue }
            best = min(best ?? r, r)
        }
        return best
    }

    private static func rank(candidate: String, query: String) -> Int? {
        if candidate == query { return 0 }
        if candidate.hasPrefix(query) { return 1 }
        let words = candidate.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        if words.contains(where: { $0.hasPrefix(query) }) { return 2 }
        if candidate.contains(query) { return 3 }
        return nil
    }

    /// Отсортировать совпадения: ранг, затем «свои» (любимые и с полки), затем по алфавиту.
    static func ranked(_ brands: [Brand], query: String, isMine: (Brand) -> Bool = { _ in false },
                       limit: Int? = nil) -> [(brand: Brand, rank: Int)] {
        let scored = brands.compactMap { b in rank(name: b.name, query: query).map { (brand: b, rank: $0, mine: isMine(b)) } }
        let sorted = scored.sorted { a, b in
            if a.rank != b.rank { return a.rank < b.rank }
            if a.mine != b.mine { return a.mine }
            return a.brand.name.localizedCaseInsensitiveCompare(b.brand.name) == .orderedAscending
        }
        let list = sorted.map { (brand: $0.brand, rank: $0.rank) }
        if let limit { return Array(list.prefix(limit)) }
        return list
    }

    // MARK: Русские названия

    /// Ключ бренда справочника → как его пишут по-русски.
    static let synonyms: [String: [String]] = {
        let list: [(String, [String])] = [
            ("Natura Siberica", ["Натура Сиберика", "Натура Сибирика"]),
            ("Belita", ["Белита", "Белита Витэкс"]),
            ("Angiopharm", ["Ангиофарм"]),
            ("Factology", ["Фактолоджи", "Фактология"]),
            ("La Roche-Posay", ["Ла Рош-Позе", "Ла Рош Позе", "Ларош"]),
            ("The Ordinary", ["Ординари", "Зе Ординари", "Орденари"]),
            ("Dear, Klairs", ["Клэрс", "Клерс", "Диар Клэрс"]),
            ("COSRX", ["Косркс", "Корикс"]),
            ("Vichy", ["Виши"]),
            ("Bioderma", ["Биодерма"]),
            ("Avène", ["Авен", "Авене"]),
            ("Uriage", ["Урьяж", "Уриаж"]),
            ("Nivea", ["Нивея"]),
            ("Garnier", ["Гарнье"]),
            ("L'Oréal Paris", ["Лореаль", "Л'Ореаль"]),
            ("Maybelline", ["Мейбелин", "Мэйбеллин"]),
            ("Clinique", ["Клиник"]),
            ("Dior", ["Диор"]),
            ("CHANEL", ["Шанель"]),
            ("MIXIT", ["Миксит"]),
            ("Librederm", ["Либридерм"]),
            ("Levrana", ["Леврана"]),
            ("TEANA", ["Теана"]),
            ("KORA", ["Кора"]),
            ("Aravia", ["Аравия"]),
            ("Holy Land", ["Холи Ленд"]),
            ("Eveline", ["Эвелин"]),
            ("Vivienne Sabo", ["Вивьен Сабо"]),
            ("ART-VISAGE", ["Арт Визаж", "Арт-Визаж"]),
            ("Luxvisage", ["Люксвизаж"]),
            ("Relouis", ["Релуи"]),
            ("Stellary", ["Стеллари"]),
            ("Influence Beauty", ["Инфлюенс"]),
            ("Weleda", ["Веледа"]),
            ("Caudalie", ["Кодали"]),
            ("Kiehl's", ["Килс"]),
            ("CeraVe", ["Цераве", "Сераве"]),
            ("Yves Rocher", ["Ив Роше"]),
            ("Organic Shop", ["Органик Шоп"]),
            ("Planeta Organica", ["Планета Органика"]),
            ("Green Mama", ["Грин Мама"]),
            ("Botavikos", ["Ботавикос"]),
            ("Missha", ["Мисша"]),
            ("Holika Holika", ["Холика Холика"]),
            ("Innisfree", ["Иннисфри"]),
            ("Laneige", ["Ланеж"]),
            ("Essence", ["Эссенс"]),
            ("Catrice", ["Катрис"]),
            ("Rimmel London", ["Риммель"]),
            ("Max Factor", ["Макс Фактор"]),
            ("DIVAGE", ["Диваж"]),
            ("Lamel", ["Ламель"]),
            ("Bourjois", ["Буржуа"]),
            ("Filorga", ["Филорга"]),
            ("Guerlain", ["Герлен"]),
            ("Givenchy", ["Живанши"]),
            ("Yves Saint Laurent", ["Ив Сен Лоран"]),
            ("Clarins", ["Кларанс"]),
            ("Lancôme", ["Ланком"]),
            ("Estée Lauder", ["Эсте Лаудер"]),
            ("The Body Shop", ["Боди Шоп"]),
            ("L'Occitane", ["Локситан"]),
            ("Faberlic", ["Фаберлик"]),
            ("Oriflame", ["Орифлейм"]),
            ("Avon", ["Эйвон"]),
            ("Beauty of Joseon", ["Бьюти оф Чосон"]),
            ("Some by Mi", ["Сам бай Ми"]),
            ("Purito", ["Пурито"]),
            ("Anua", ["Ануа"]),
            ("Medi-Peel", ["Меди Пил"]),
            ("Bielenda", ["Биленда"]),
            ("Darphin", ["Дарфин"]),
            ("Ducray", ["Дюкре"]),
        ]
        var map: [String: [String]] = [:]
        for (name, ru) in list { map[Brand.key(for: name), default: []] += ru }
        return map
    }()
}
