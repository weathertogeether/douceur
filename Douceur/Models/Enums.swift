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

    var id: String { rawValue }

    static let selectableCases: [ProductState] = [
        .closed, .open, .awaitingTesting, .testing, .permanentCare,
        .toGift, .toDiscard, .archived
    ]

    var title: String {
        switch self {
        case .closed, .purchased: "Закрыто"
        case .open: "Открыто"
        case .awaitingTesting: "Ждёт тестирования"
        case .testing, .inUse: "Тестирую"
        case .permanentCare: "Постоянный уход"
        case .toGift: "Подарить"
        case .toDiscard: "Выбросить"
        case .finished, .gone, .archived: "Архив"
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
        }
    }

    var isActive: Bool {
        switch self {
        case .finished, .gone, .archived: false
        default: true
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
        case .undecided: "Ещё не поняла"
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

    var id: String { rawValue }

    var title: String {
        switch self {
        case .face: "Лицо"
        case .body: "Тело"
        case .hair: "Волосы"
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

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cream: "Крем"
        case .serum: "Сыворотка"
        case .toner: "Тонер"
        case .mask: "Маска"
        case .cleanser: "Очищение"
        case .eyeCream: "Крем для глаз"
        case .faceOil: "Масло для лица"
        case .faceScrub: "Скраб и пилинг"
        case .spf: "SPF"
        case .shampoo: "Шампунь"
        case .hairCare: "Уход за волосами"
        case .conditioner: "Кондиционер"
        case .hairMask: "Маска для волос"
        case .leaveInCare: "Несмываемый уход"
        case .hairOil: "Масло для волос"
        case .scalpCare: "Уход за кожей головы"
        case .bodyCare: "Уход за телом"
        case .bodyCleanser: "Очищение тела"
        case .bodyCream: "Крем и лосьон"
        case .bodyScrub: "Скраб для тела"
        case .bodyOil: "Масло для тела"
        case .bodySPF: "SPF для тела"
        case .decorative: "Декоративная"
        case .primer: "Праймер"
        case .foundation: "Тональное средство"
        case .concealer: "Консилер"
        case .powder: "Пудра"
        case .blush: "Румяна"
        case .bronzer: "Бронзер"
        case .highlighter: "Хайлайтер"
        case .browMakeup: "Брови"
        case .eyeshadow: "Тени"
        case .mascara: "Тушь"
        case .eyeliner: "Подводка"
        case .lipstick: "Помада"
        case .lipGloss: "Блеск для губ"
        case .settingSpray: "Фиксатор макияжа"
        case .bodyMakeup: "Тон для тела"
        case .bodyHighlighter: "Хайлайтер для тела"
        case .bodyGlitter: "Блёстки для тела"
        case .hairColor: "Краска для волос"
        case .hairTint: "Оттеночное средство"
        case .hairGlitter: "Блёстки и цветной спрей"
        case .fragrance: "Парфюм"
        case .other: "Другое"
        }
    }

    var group: BeautyGroup {
        switch self {
        case .fragrance, .other:
            .other
        case .decorative, .primer, .foundation, .concealer, .powder, .blush, .bronzer,
             .highlighter, .browMakeup, .eyeshadow, .mascara, .eyeliner, .lipstick,
             .lipGloss, .settingSpray, .bodyMakeup, .bodyHighlighter, .bodyGlitter,
             .hairColor, .hairTint, .hairGlitter:
            .makeup
        default:
            .care
        }
    }

    var area: BeautyArea? {
        switch self {
        case .cream, .serum, .toner, .mask, .cleanser, .eyeCream, .faceOil, .faceScrub, .spf,
             .decorative, .primer, .foundation, .concealer, .powder, .blush, .bronzer,
             .highlighter, .browMakeup, .eyeshadow, .mascara, .eyeliner, .lipstick,
             .lipGloss, .settingSpray:
            .face
        case .bodyCare, .bodyCleanser, .bodyCream, .bodyScrub, .bodyOil, .bodySPF,
             .bodyMakeup, .bodyHighlighter, .bodyGlitter:
            .body
        case .shampoo, .hairCare, .conditioner, .hairMask, .leaveInCare, .hairOil, .scalpCare,
             .hairColor, .hairTint, .hairGlitter:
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
        case .bought: "Купила"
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
        case .notStarted: "Не начала"
        case .testing: "Тестирую"
        case .contentReady: "Контент готов"
        case .published: "Опубликовано"
        }
    }
}
