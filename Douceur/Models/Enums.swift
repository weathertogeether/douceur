import Foundation

/// Состояние продукта: где он сейчас находится в жизненном цикле.
enum ProductState: String, Codable, CaseIterable, Identifiable {
    case purchased
    case awaitingTesting
    case inUse
    case finished
    case toGift
    case toDiscard
    case gone
    case archived

    var id: String { rawValue }

    var title: String {
        switch self {
        case .purchased: "Куплено / получено"
        case .awaitingTesting: "Ждёт тестирования"
        case .inUse: "Использую"
        case .finished: "Закончилось"
        case .toGift: "Подарить"
        case .toDiscard: "Выбросить"
        case .gone: "Подарено / выброшено"
        case .archived: "Архив"
        }
    }

    var systemImage: String {
        switch self {
        case .purchased: "bag"
        case .awaitingTesting: "hourglass"
        case .inUse: "sparkles"
        case .finished: "checkmark.circle"
        case .toGift: "gift"
        case .toDiscard: "trash"
        case .gone: "archivebox"
        case .archived: "cabinet"
        }
    }

    /// «Живые» состояния, в которых продукт ещё может требовать внимания.
    var isActive: Bool {
        switch self {
        case .purchased, .awaitingTesting, .inUse, .toGift, .toDiscard: true
        case .finished, .gone, .archived: false
        }
    }
}

/// Отношение к продукту — независимо от состояния.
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

enum ProductCategory: String, Codable, CaseIterable, Identifiable {
    case cream
    case serum
    case toner
    case mask
    case cleanser
    case shampoo
    case hairCare
    case bodyCare
    case decorative
    case fragrance
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cream: "Крем"
        case .serum: "Сыворотка"
        case .toner: "Тоник"
        case .mask: "Маска"
        case .cleanser: "Очищение"
        case .shampoo: "Шампунь"
        case .hairCare: "Уход за волосами"
        case .bodyCare: "Уход за телом"
        case .decorative: "Декоративная"
        case .fragrance: "Парфюм"
        case .other: "Другое"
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
