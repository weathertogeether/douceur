import Foundation

/// Поиск брендов (решение основательницы 20.12): по вхождению — бренды переименовываются
/// (shik → shikstudio), но совпадения с начала выше. Плюс русские названия как синонимы.
enum BrandSearch {
    /// Насколько хорошо бренд подходит: 0 — точно, 1 — с начала названия, 2 — с начала любого слова
    /// или по русскому названию, 3 — где-то внутри; nil — не подходит.
    /// Сравниваем без пробелов, дефисов, точек, апострофов и & (QA run 8, B2): «art visage» → ART-VISAGE.
    static func rank(name: String, query rawQuery: String) -> Int? {
        let query = compact(rawQuery)
        guard !query.isEmpty else { return nil }
        var best = rank(words: words(name), query: query)
        for synonym in synonyms[Brand.key(for: name)] ?? [] {
            // Русское название — не «начинается с» самого бренда: не выше ранга 2 (B4).
            guard let r = rank(words: words(synonym), query: query) else { continue }
            best = min(best ?? 99, max(r, 2))
        }
        return best
    }

    /// Строка без регистра, диакритики, пробелов и знаков.
    static func compact(_ text: String) -> String {
        String(Brand.key(for: text).filter { $0.isLetter || $0.isNumber })
    }

    private static func words(_ text: String) -> [String] {
        Brand.key(for: text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }

    private static func rank(words: [String], query: String) -> Int? {
        let whole = words.joined()
        guard !whole.isEmpty else { return nil }
        if whole == query { return 0 }
        if whole.hasPrefix(query) { return 1 }
        // С начала любого слова, в том числе через несколько слов: «visage» и «sibe» → Natura Siberica.
        for i in words.indices.dropFirst() where words[i...].joined().hasPrefix(query) { return 2 }
        if whole.contains(query) { return 3 }
        return nil
    }

    /// Отсортировать совпадения: ранг, затем «свои» (любимые и с полки), затем популярные, затем по алфавиту.
    static func ranked(_ brands: [Brand], query: String, isMine: (Brand) -> Bool = { _ in false },
                       limit: Int? = nil) -> [(brand: Brand, rank: Int)] {
        let scored = brands.compactMap { b in
            rank(name: b.name, query: query).map { (brand: b, rank: $0, mine: isMine(b), popular: isPopular(b.name)) }
        }
        let sorted = scored.sorted { a, b in
            if a.rank != b.rank { return a.rank < b.rank }
            if a.mine != b.mine { return a.mine }
            if a.popular != b.popular { return a.popular }
            return a.brand.name.localizedCaseInsensitiveCompare(b.brand.name) == .orderedAscending
        }
        let list = sorted.map { (brand: $0.brand, rank: $0.rank) }
        if let limit { return Array(list.prefix(limit)) }
        return list
    }

    static func isPopular(_ name: String) -> Bool { popular.contains(Brand.key(for: name)) }

    // MARK: Популярные

    /// Известные бренды (QA run 8, B1): при равном ранге идут выше алфавита — COSRX на «cos».
    static let popular: Set<String> = Set([
            "COSRX",
            "The Ordinary",
            "La Roche-Posay",
            "CeraVe",
            "Vichy",
            "Bioderma",
            "Avène",
            "Uriage",
            "Dear, Klairs",
            "Some by Mi",
            "Beauty of Joseon",
            "Purito",
            "Isntree",
            "Round Lab",
            "Anua",
            "SKIN1004",
            "Medi-Peel",
            "Missha",
            "Holika Holika",
            "Etude",
            "Innisfree",
            "Laneige",
            "Sulwhasoo",
            "Dr.Jart+",
            "Torriden",
            "Mixsoon",
            "celimax",
            "AXIS-Y",
            "Abib",
            "Pyunkang Yul",
            "Benton",
            "Heimish",
            "Banila Co",
            "Ma:nyo",
            "Skin&Lab",
            "Mizon",
            "Tony Moly",
            "Erborian",
            "Nivea",
            "Garnier",
            "L'Oréal Paris",
            "Maybelline",
            "NYX",
            "MAC",
            "Clinique",
            "Estée Lauder",
            "Lancôme",
            "Dior",
            "CHANEL",
            "Guerlain",
            "Givenchy",
            "Yves Saint Laurent",
            "Armani Beauty",
            "Clarins",
            "Shiseido",
            "Kiehl's",
            "Caudalie",
            "Nuxe",
            "Filorga",
            "Sisley Paris",
            "La Mer",
            "Darphin",
            "Paula's Choice",
            "Drunk Elephant",
            "Glossier",
            "Fenty Beauty by Rihanna",
            "Rare Beauty by Selena Gomez",
            "rhode",
            "Charlotte Tilbury",
            "Benefit",
            "Too Faced",
            "Urban Decay",
            "NARS",
            "Huda Beauty",
            "Bobbi Brown",
            "Make Up For Ever",
            "Tom Ford",
            "Hourglass",
            "Anastasia Beverly Hills",
            "Pupa",
            "Essence",
            "Catrice",
            "Rimmel London",
            "Max Factor",
            "Bourjois",
            "Inglot",
            "Clé de Peau Beauté",
            "Natura Siberica",
            "Belita",
            "Angiopharm",
            "Factology",
            "ART&FACT",
            "Librederm",
            "MIXIT",
            "Organic Kitchen",
            "Lamel",
            "Premium Professional",
            "Name Skin Care",
            "Levrana",
            "TEANA",
            "KORA",
            "Aravia",
            "Holy Land",
            "Vivienne Sabo",
            "Luxvisage",
            "Relouis",
            "Stellary",
            "Influence Beauty",
            "ART-VISAGE",
            "DIVAGE",
            "Eveline",
            "Planeta Organica",
            "Organic Shop",
            "Чистая линия",
            "Green Mama",
            "Botavikos",
            "Faberlic",
            "Oriflame",
            "Avon",
            "Yves Rocher",
            "The Body Shop",
            "L'Occitane",
            "Weleda",
            "Bielenda",
            "Ducray",
            "Eucerin",
            "A-Derma",
            "SVR",
            "Noreva",
            "Topicrem",
            "Embryolisse",
            "Olaplex",
            "Kérastase",
            "Moroccanoil",
            "Davines",
            "Aesop",
            "SHIK",
            "SHIK studio",
            "Elizavecca",
            "By Wishtrend",
            "Haruharu Wonder",
            "Jumiso",
            "Numbuzin",
            "Medicube",
            "VT Cosmetics",
            "Aestura",
            "Illiyoon",
            "Dr. Ceuracle",
            "I'm From",
            "Hada Labo",
            "Kose",
            "Canmake",
            "DHC",
            "Fancl"
    ].map { Brand.key(for: $0) })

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
            // Сборка 24: китайские, корейские, японские и российские бренды масс- и мидл-сегмента.
            ("Kans", ["Канс"]),
            ("Chando", ["Чандо"]),
            ("Proya", ["Проя"]),
            ("Focallure", ["Фокалюр", "Фокаллюр"]),
            ("Zeesea", ["Зиси"]),
            ("Pinkflash", ["Пинкфлеш", "Пинк флеш"]),
            ("Flower Knows", ["Флауэр Ноуз"]),
            ("Carslan", ["Карслан"]),
            ("Winona", ["Винона"]),
            ("Hince", ["Хинс"]),
            ("The Saem", ["Зе Саем", "Саем"]),
            ("Jigott", ["Джиготт"]),
            ("Deoproce", ["Деопрос"]),
            ("Ekel", ["Экель"]),
            ("Kerasys", ["Керасис"]),
            ("Elastine", ["Эластин"]),
            ("Laka", ["Лака"]),
            ("Senka", ["Сенка"]),
            ("Mentholatum", ["Ментолатум"]),
            ("Physiogel", ["Физиогель"]),
            ("Ollin Professional", ["Оллин", "Олин"]),
            ("Elskin", ["Элскин"]),
            ("Lab Biome", ["Лаб Биом"]),
            ("Ninelle", ["Нинель"]),
            ("Parisa", ["Париса"]),
            ("Eva Mosaic", ["Ева Мозаик"]),
            ("Liv Delano", ["Лив Делано"]),
            ("Modum", ["Модум"]),
            ("Kleona", ["Клеона"]),
            ("Siberina", ["Сиберина"]),
            ("Ecolab", ["Эколаб"]),
            ("Seven7een", ["Севентин"]),
            ("Gloria", ["Глория"]),
            ("Lavelle Collection", ["Лавелле"]),
            ("Belita", ["Bielita"]),
            ("BELKOSMEX", ["Белкосмекс"]),
            ("Kiko Milano", ["Кико"]),
        ]
        var map: [String: [String]] = [:]
        for (name, ru) in list { map[Brand.key(for: name), default: []] += ru }
        return map
    }()
}
