import Foundation

enum ProductState: String, Codable, CaseIterable, Identifiable {
    case closed
    case open
    case awaitingTesting
    case testing
    case permanentCare
    case toGift
    case toDiscard
    case archived

    // Исходные raw-значения сохранены для чтения старых хранилищ.
    case purchased
    case inUse
    case finished
    case gone
    /// Закончилось — ждёт «Купила снова» (добавлено в конце, сохранённые значения не меняются).
    case refill

    var id: String { rawValue }

    static let selectableCases: [ProductState] = [
        .closed, .open, .awaitingTesting, .testing, .permanentCare,
        .toGift, .toDiscard, .archived
    ]

    var title: String {
        switch self {
        case .closed, .purchased: L("Новое")
        case .open: L("Открыто")
        case .awaitingTesting: L("Ждёт тестирования")
        case .testing, .inUse: L("Тестирую")
        case .permanentCare: L("Постоянный уход")
        case .toGift: L("Подарить")
        case .toDiscard: L("Выбросить")
        case .finished, .gone, .archived: L("Архив")
        case .refill: L("Пора обновить")
        }
    }

    var systemImage: String {
        switch self {
        case .closed, .purchased: "lock"
        case .open: "lock.open"
        case .awaitingTesting: "hourglass"
        case .testing, .inUse: "sparkles"
        case .permanentCare: "repeat"
        case .toGift: "gift"
        case .toDiscard: "trash"
        case .finished, .gone, .archived: "archivebox"
        case .refill: "arrow.triangle.2.circlepath"
        }
    }

    /// На полке: не закончилось и не в архиве.
    var isActive: Bool {
        switch self {
        case .finished, .gone, .archived, .refill: false
        default: true
        }
    }

    /// В архиве (без «Обновить»).
    var isArchived: Bool {
        switch self {
        case .finished, .gone, .archived: true
        default: false
        }
    }

    var impliesOpened: Bool {
        switch self {
        case .open, .testing, .permanentCare, .inUse: true
        default: false
        }
    }

    var modernized: ProductState {
        switch self {
        case .purchased: .closed
        case .inUse: .testing
        case .finished, .gone: .archived
        default: self
        }
    }
}

/// Исходные значения сохранены для миграции в независимые признаки продукта.
enum Attitude: String, Codable, CaseIterable, Identifiable {
    case undecided
    case favorite
    case staple
    case neutral
    case notSuitable

    var id: String { rawValue }

    var title: String {
        switch self {
        case .undecided: L("Пока непонятно")
        case .favorite: L("Любимое")
        case .staple: L("Постоянный уход")
        case .neutral: L("Нейтрально")
        case .notSuitable: L("Не подошло")
        }
    }
}

enum BeautyGroup: String, Codable, CaseIterable, Identifiable {
    case care
    case makeup
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .care: L("Уход")
        case .makeup: L("Макияж")
        case .other: L("Ещё##раздел")
        }
    }
}

enum BeautyArea: String, Codable, CaseIterable, Identifiable {
    case face
    case body
    case hair
    // Зоны косметички (добавлены в конце, сохранённые значения не меняются).
    case eyes
    case lips
    case brows
    /// Прежняя общая зона «Тело и волосы» косметички. С 30.12 зоны раздельные, значение нужно только для старых данных.
    case extra

    var id: String { rawValue }

    var title: String {
        switch self {
        case .face: L("Лицо")
        case .body: L("Тело")
        case .hair: L("Волосы")
        case .eyes: L("Глаза")
        case .lips: L("Губы")
        case .brows: L("Брови")
        case .extra: L("Тело и волосы")
        }
    }

    /// Подпись зоны в строке «Помада · губы».
    var inlineTitle: String { title.lowercased() }
}

extension BeautyGroup {
    /// Зоны раздела по порядку: у ухода — лицо, тело, волосы; у косметички — лицо, глаза, губы, брови, тело, волосы.
    var areas: [BeautyArea] {
        switch self {
        // 1.2 (17): в уходе появились «Губы» и «Брови и ресницы».
        case .care: [.face, .body, .hair, .lips, .brows]
        case .makeup: [.face, .eyes, .lips, .brows, .body, .hair]
        case .other: []
        }
    }
}

enum ProductCategory: String, Codable, CaseIterable, Identifiable {
    case cream
    case serum
    case toner
    case mask
    case cleanser
    case eyeCream
    case faceOil
    case faceScrub
    case spf
    case shampoo
    case hairCare
    case conditioner
    case hairMask
    case leaveInCare
    case hairOil
    case scalpCare
    case bodyCare
    case bodyCleanser
    case bodyCream
    case bodyScrub
    case bodyOil
    case bodySPF
    case decorative
    case primer
    case foundation
    case concealer
    case powder
    case blush
    case bronzer
    case highlighter
    case browMakeup
    case eyeshadow
    case mascara
    case eyeliner
    case lipstick
    case lipGloss
    case settingSpray
    case bodyMakeup
    case bodyHighlighter
    case bodyGlitter
    case hairColor
    case hairTint
    case hairGlitter
    case fragrance
    case other
    // Добавлены позже — в конце, чтобы не трогать сохранённые значения.
    case eyeshadowPalette
    case lipLiner
    case lipTint
    case colorCorrector
    case browGel
    // 1.2 (17): порядок по этапам (решение основательницы 19.12). Новые — в конце.
    case faceActives
    case lipScrub
    case lipBalm
    case lipCareOil
    case lashBrowSerum
    case lashBrowOil
    case faceBrushes
    case eyeshadowBase
    case creamEyeshadow
    case eyePencil
    case eyeBrushes
    case lipOil
    case lipBrushes
    case browMascara
    case browShadow
    case browBrushes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cream: L("Крем")
        case .serum: L("Сыворотка")
        case .toner: L("Тонер")
        case .mask: L("Маски")
        case .cleanser: L("Очищение")
        case .eyeCream: L("Крем для глаз")
        case .faceOil: L("Масло для лица")
        case .faceScrub: L("Скраб и пилинг")
        case .spf: "SPF"
        case .shampoo: L("Шампунь")
        case .hairCare: L("Уход за волосами")
        case .conditioner: L("Кондиционер")
        case .hairMask: L("Маска")
        case .leaveInCare: L("Несмываемый уход")
        case .hairOil: L("Масло для волос")
        case .scalpCare: L("Пилинг")
        case .bodyCare: L("Уход за телом")
        case .bodyCleanser: L("Очищение")
        case .bodyCream: L("Крем и лосьон")
        case .bodyScrub: L("Скраб")
        case .bodyOil: L("Масло")
        case .bodySPF: L("SPF для тела")
        case .decorative: L("Макияж")
        case .primer: L("База под макияж")
        case .foundation: L("Тональное средство")
        case .concealer: L("Консилер")
        case .powder: L("Пудра")
        case .blush: L("Румяна")
        case .bronzer: L("Бронзер")
        case .highlighter: L("Хайлайтер")
        case .browMakeup: L("Карандаш")
        case .eyeshadow: L("Сухие тени")
        case .mascara: L("Тушь")
        case .eyeliner: L("Подводка")
        case .lipstick: L("Помада")
        case .lipGloss: L("Блеск")
        case .settingSpray: L("Фиксатор макияжа")
        case .bodyMakeup: L("Тон для тела")
        case .bodyHighlighter: L("Хайлайтер для тела")
        case .bodyGlitter: L("Блёстки для тела")
        case .hairColor: L("Краска для волос")
        case .hairTint: L("Оттеночное средство")
        case .hairGlitter: L("Блёстки и цветной спрей")
        case .fragrance: L("Парфюм")
        case .other: L("Другое")
        case .eyeshadowPalette: L("Палетка теней")
        case .lipLiner: L("Карандаш")
        case .lipTint: L("Тинт")
        case .colorCorrector: L("Корректор")
        case .browGel: L("Гель")
        case .faceActives: L("Активы")
        case .lipScrub: L("Скраб")
        case .lipBalm: L("Бальзам##губы")
        case .lipCareOil: L("Масло")
        case .lashBrowSerum: L("Сыворотка")
        case .lashBrowOil: L("Масло")
        case .faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes: L("Кисти")
        case .eyeshadowBase: L("База под тени")
        case .creamEyeshadow: L("Кремовые тени")
        case .eyePencil: L("Карандаш")
        case .lipOil: L("Масло")
        case .browMascara: L("Тушь")
        case .browShadow: L("Тени")
        }
    }

    var group: BeautyGroup {
        switch self {
        case .fragrance, .other:
            .other
        case .decorative, .primer, .foundation, .concealer, .powder, .blush, .bronzer,
             .highlighter, .browMakeup, .eyeshadow, .mascara, .eyeliner, .lipstick,
             .lipGloss, .settingSpray, .bodyMakeup, .bodyHighlighter, .bodyGlitter,
             .hairColor, .hairTint, .hairGlitter,
             .eyeshadowPalette, .lipLiner, .lipTint, .colorCorrector, .browGel,
             .faceBrushes, .eyeshadowBase, .creamEyeshadow, .eyePencil, .eyeBrushes, .lipOil, .lipBrushes,
             .browMascara, .browShadow, .browBrushes:
            .makeup
        default:
            .care
        }
    }

    var area: BeautyArea? {
        switch self {
        case .cream, .serum, .toner, .mask, .cleanser, .eyeCream, .faceOil, .faceScrub, .spf,
             .decorative, .primer, .foundation, .concealer, .colorCorrector, .powder, .blush, .bronzer,
             .highlighter, .settingSpray, .faceActives, .faceBrushes:
            .face
        case .eyeshadow, .eyeshadowPalette, .mascara, .eyeliner,
             .eyeshadowBase, .creamEyeshadow, .eyePencil, .eyeBrushes:
            .eyes
        case .lipstick, .lipGloss, .lipLiner, .lipTint, .lipOil, .lipBrushes,
             .lipScrub, .lipBalm, .lipCareOil:
            .lips
        case .browMakeup, .browGel, .browMascara, .browShadow, .browBrushes,
             .lashBrowSerum, .lashBrowOil:
            .brows
        case .bodyMakeup, .bodyHighlighter, .bodyGlitter,
             .bodyCare, .bodyCleanser, .bodyCream, .bodyScrub, .bodyOil, .bodySPF:
            .body
        case .hairColor, .hairTint, .hairGlitter,
             .shampoo, .hairCare, .conditioner, .hairMask, .leaveInCare, .hairOil, .scalpCare:
            .hair
        case .fragrance, .other:
            nil
        }
    }
}

enum ProductSource: String, Codable, CaseIterable, Identifiable {
    case bought
    case gifted
    case brandPR

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bought: L("Куплено")
        case .gifted: L("Подарили")
        case .brandPR: L("От бренда")
        }
    }
}

/// Статус работы над сотрудничеством по получению от бренда.
enum ShipmentStatus: String, Codable, CaseIterable, Identifiable {
    case notStarted
    case testing
    case contentReady
    case published

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notStarted: L("Не начато")
        case .testing: L("Тестирую")
        case .contentReady: L("Контент готов")
        case .published: L("Опубликовано")
        }
    }
}

extension ProductCategory {
    var isBrush: Bool { [.faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes].contains(self) }
}
