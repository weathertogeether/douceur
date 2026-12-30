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
        case .closed, .purchased: "Новое"
        case .open: "Открыто"
        case .awaitingTesting: "Ждёт тестирования"
        case .testing, .inUse: "Тестирую"
        case .permanentCare: "Постоянный уход"
        case .toGift: "Подарить"
        case .toDiscard: "Выбросить"
        case .finished, .gone, .archived: "Архив"
        case .refill: "Пора обновить"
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
        case .undecided: "Пока непонятно"
        case .favorite: "Любимое"
        case .staple: "Постоянный уход"
        case .neutral: "Нейтрально"
        case .notSuitable: "Не подошло"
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
        case .care: "Уход"
        case .makeup: "Макияж"
        case .other: "Ещё"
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
        case .face: "Лицо"
        case .body: "Тело"
        case .hair: "Волосы"
        case .eyes: "Глаза"
        case .lips: "Губы"
        case .brows: "Брови"
        case .extra: "Тело и волосы"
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
        case .cream: "Крем"
        case .serum: "Сыворотка"
        case .toner: "Тонер"
        case .mask: "Маски"
        case .cleanser: "Очищение"
        case .eyeCream: "Крем для глаз"
        case .faceOil: "Масло для лица"
        case .faceScrub: "Скраб и пилинг"
        case .spf: "SPF"
        case .shampoo: "Шампунь"
        case .hairCare: "Уход за волосами"
        case .conditioner: "Кондиционер"
        case .hairMask: "Маска"
        case .leaveInCare: "Несмываемый уход"
        case .hairOil: "Масло для волос"
        case .scalpCare: "Пилинг"
        case .bodyCare: "Уход за телом"
        case .bodyCleanser: "Очищение"
        case .bodyCream: "Крем и лосьон"
        case .bodyScrub: "Скраб"
        case .bodyOil: "Масло"
        case .bodySPF: "SPF для тела"
        case .decorative: "Макияж"
        case .primer: "База под макияж"
        case .foundation: "Тональное средство"
        case .concealer: "Консилер"
        case .powder: "Пудра"
        case .blush: "Румяна"
        case .bronzer: "Бронзер"
        case .highlighter: "Хайлайтер"
        case .browMakeup: "Карандаш"
        case .eyeshadow: "Сухие тени"
        case .mascara: "Тушь"
        case .eyeliner: "Подводка"
        case .lipstick: "Помада"
        case .lipGloss: "Блеск"
        case .settingSpray: "Фиксатор макияжа"
        case .bodyMakeup: "Тон для тела"
        case .bodyHighlighter: "Хайлайтер для тела"
        case .bodyGlitter: "Блёстки для тела"
        case .hairColor: "Краска для волос"
        case .hairTint: "Оттеночное средство"
        case .hairGlitter: "Блёстки и цветной спрей"
        case .fragrance: "Парфюм"
        case .other: "Другое"
        case .eyeshadowPalette: "Палетка теней"
        case .lipLiner: "Карандаш"
        case .lipTint: "Тинт"
        case .colorCorrector: "Корректор"
        case .browGel: "Гель"
        case .faceActives: "Активы"
        case .lipScrub: "Скраб"
        case .lipBalm: "Бальзам"
        case .lipCareOil: "Масло"
        case .lashBrowSerum: "Сыворотка"
        case .lashBrowOil: "Масло"
        case .faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes: "Кисти"
        case .eyeshadowBase: "База под тени"
        case .creamEyeshadow: "Кремовые тени"
        case .eyePencil: "Карандаш"
        case .lipOil: "Масло"
        case .browMascara: "Тушь"
        case .browShadow: "Тени"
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
        case .bought: "Куплено"
        case .gifted: "Подарили"
        case .brandPR: "От бренда"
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
        case .notStarted: "Не начато"
        case .testing: "Тестирую"
        case .contentReady: "Контент готов"
        case .published: "Опубликовано"
        }
    }
}

extension ProductCategory {
    var isBrush: Bool { [.faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes].contains(self) }
}
