import Foundation
import SwiftData
import SwiftUI
import UIKit

/// Подборка средств под событие или задачу («Образ на Новый год», «Поездка»).
/// Многие-ко-многим через uid средств: средство может быть в нескольких подборках,
/// удаление или «Разобрать» не трогает сами средства.
/// Встроенная «Поездка» бесплатна, свои подборки входят в Pro.
/// Каждое хранимое свойство со значением по умолчанию: так работает лёгкая миграция SwiftData.
@Model
final class ProductCollection {
    var uid: String = UUID().uuidString
    var name: String = ""
    /// Дата события (необязательно): «через 9 дн» на экране подборки.
    var eventDate: Date?
    var createdAt: Date = Date.now
    /// «Завершить»: подборка уходит в архив, средства остаются на полке.
    var isArchived: Bool = false
    /// Встроенная «Поездка» (вместо прежней отметки «Беру в поездки»): её нельзя разобрать, только очистить.
    var isBuiltIn: Bool = false
    /// Готовая обложка (`CollectionCover.id`) или `CollectionCover.customID` для своего фото.
    var coverID: String = CollectionCover.defaultID
    /// Своё фото обложки (Pro). Лежит отдельным файлом, а не в базе.
    @Attribute(.externalStorage) var customCoverData: Data?
    var productUIDs: [String] = []

    init(name: String, eventDate: Date? = nil, coverID: String = CollectionCover.defaultID, isBuiltIn: Bool = false) {
        self.name = name
        self.eventDate = eventDate
        self.coverID = coverID
        self.isBuiltIn = isBuiltIn
    }

    func contains(_ product: Product) -> Bool { productUIDs.contains(product.uid) }

    func add(_ uids: [String]) {
        for uid in uids where !productUIDs.contains(uid) { productUIDs.append(uid) }
    }

    func remove(_ uid: String) {
        productUIDs.removeAll { $0 == uid }
    }

    /// Средства подборки, которые сейчас на полке, в порядке добавления.
    func products(from all: [Product]) -> [Product] {
        productUIDs.compactMap { uid in all.first { $0.uid == uid && $0.isOnShelf } }
    }

    /// Дней до события; nil, если даты нет.
    var daysUntilEvent: Int? {
        guard let eventDate else { return nil }
        let c = Calendar.current
        return c.dateComponents([.day], from: c.startOfDay(for: .now), to: c.startOfDay(for: eventDate)).day
    }

    /// «через 9 дн», «сегодня», «завтра», «прошло».
    var eventChipText: String? {
        guard let days = daysUntilEvent else { return nil }
        if days < 0 { return L("прошло") }
        if days == 0 { return L("сегодня") }
        if days == 1 { return L("завтра") }
        return L("через \(days) дн")
    }

    /// Подпись в списках: «6 средств · через 9 дн».
    func caption(count: Int) -> String {
        [BloomFormat.products(count), eventChipText].compactMap { $0 }.joined(separator: " · ")
    }

    /// Готовая обложка подборки (одна для обеих тем).
    var cover: CollectionCover { CollectionCover.find(coverID) }

    /// Картинка обложки: своё фото, иначе готовая из набора.
    var coverImage: UIImage? {
        if coverID == CollectionCover.customID, let data = customCoverData, let image = UIImage(data: data) { return image }
        return cover.image
    }

    /// Тёмная ли обложка: от этого зависит цвет времени и значков в строке состояния.
    var coverIsDark: Bool {
        if coverID == CollectionCover.customID, let data = customCoverData {
            return CollectionCover.isDark(photo: data)
        }
        return cover.isDark
    }
}

// MARK: - Готовые обложки

/// Готовая обложка подборки: картинка лежит в Resources/Art как `cover-<id>.jpg`. Все готовые обложки бесплатны.
struct CollectionCover: Identifiable, Hashable {
    let id: String
    let isDark: Bool
    /// Для VoiceOver: подписей под обложками в выборе нет.
    let title: String

    var imageName: String { "cover-\(id).jpg" }
    var image: UIImage? { UIImage(named: imageName) }

    static let defaultID = "aqua-gel"
    static let customID = "custom"
    /// Обложка встроенной «Поездки»: ночное небо в обеих темах (28.12).
    static let tripID = "dark-stars"
    /// Прежняя обложка «по теме» из сборки 26: в базе заменяется на `tripID` при запуске.
    static let legacyAutoStarsID = "auto-stars"

    static let light: [CollectionCover] = [
        .init(id: "aqua-gel", isDark: false, title: L("Аква-гель")),
        .init(id: "cream", isDark: false, title: L("Розовый крем")),
        .init(id: "periwinkle-serum", isDark: false, title: L("Голубая сыворотка")),
        .init(id: "mint-mousse", isDark: false, title: L("Мятный мусс")),
        .init(id: "duo-gel-cream", isDark: false, title: L("Гель и крем")),
        .init(id: "lavender-balm", isDark: false, title: L("Лавандовый бальзам")),
        .init(id: "foundation", isDark: false, title: L("Тональные оттенки")),
        .init(id: "lipstick", isDark: false, title: L("Помада")),
        .init(id: "lip-gloss", isDark: false, title: L("Блеск для губ")),
        .init(id: "stars-light", isDark: false, title: L("Светлое небо со звёздами")),
    ]

    static let dark: [CollectionCover] = [
        .init(id: "dark-blue-gel", isDark: true, title: L("Синий гель")),
        .init(id: "dark-glass-flower", isDark: true, title: L("Стеклянный цветок")),
        .init(id: "dark-flowers", isDark: true, title: L("Цветы на тёмном")),
        .init(id: "dark-chrome-butterflies", isDark: true, title: L("Бабочки")),
        .init(id: "dark-stars", isDark: true, title: L("Ночное небо")),
        .init(id: "dark-newyear-ornaments", isDark: true, title: L("Ёлочные шары")),
        .init(id: "dark-newyear-bunnies", isDark: true, title: L("Новогодние зайцы")),
    ]

    static let all = light + dark

    static func find(_ id: String) -> CollectionCover {
        let known = id == legacyAutoStarsID ? tripID : id
        return all.first { $0.id == known } ?? light[0]
    }

    /// Обложка новой подборки: светлые по кругу, чтобы соседние подборки различались.
    /// `existingCount` считает и встроенную «Поездку», поэтому первая своя получает вторую по списку.
    static func next(existingCount: Int) -> CollectionCover {
        light[max(existingCount, 0) % light.count]
    }

    /// Своё фото: тёмное оно или светлое в верхней трети (там строка состояния).
    private static var darknessCache: [Int: Bool] = [:]
    static func isDark(photo data: Data) -> Bool {
        let key = data.hashValue
        if let cached = darknessCache[key] { return cached }
        guard let cg = UIImage(data: data)?.cgImage else { return false }
        let w = 8, h = 8
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let dark: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            // Рисуем только верхнюю треть картинки, растянув её на всю маленькую канву.
            ctx.draw(cg, in: CGRect(x: 0, y: -h * 2, width: w, height: h * 3))
            var sum = 0.0
            for i in 0..<(w * h) {
                sum += 0.299 * Double(buffer[i * 4]) + 0.587 * Double(buffer[i * 4 + 1]) + 0.114 * Double(buffer[i * 4 + 2])
            }
            return sum / Double(w * h) < 140
        }
        darknessCache[key] = dark
        return dark
    }
}

// MARK: - «Беру в поездки» → подборка «Поездка»

enum CollectionMigration {
    /// Флаг «обложка "Поездки" уже переведена с прежнего «Аква-геля» на звёзды».
    static let autoCoverFlag = "trip-auto-cover-migrated"

    /// Встроенная «Поездка»: создаётся один раз при запуске, в неё переносятся средства с прежней отметкой.
    @discardableResult
    static func ensureTrip(context: ModelContext) -> ProductCollection? {
        let all = (try? context.fetch(FetchDescriptor<ProductCollection>())) ?? []
        let defaults = UserDefaults.standard
        if let existing = all.first(where: \.isBuiltIn) {
            // Сборка 26 хранила обложку «по теме»: теперь обложка одна, ночное небо.
            if existing.coverID == CollectionCover.legacyAutoStarsID {
                existing.coverID = CollectionCover.tripID
                try? context.save()
            }
            // Один раз для уже установленных: прежний «Аква-гель» по умолчанию меняем на ночное небо.
            // Если обложку выбирали вручную, не трогаем.
            if !defaults.bool(forKey: autoCoverFlag) {
                if existing.coverID == CollectionCover.defaultID {
                    existing.coverID = CollectionCover.tripID
                    try? context.save()
                }
                defaults.set(true, forKey: autoCoverFlag)
            }
            return existing
        }
        let trip = ProductCollection(name: L("Поездка"), coverID: CollectionCover.tripID, isBuiltIn: true)
        defaults.set(true, forKey: autoCoverFlag)
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        trip.productUIDs = products.filter(\.isTravel).map(\.uid)
        context.insert(trip)
        try? context.save()
        return trip
    }
}

// MARK: - Демо-данные для снимков

enum CollectionDemo {
    /// Подборки для снимков и тестов: «Поездка» (встроенная) и две свои.
    static func seed(context: ModelContext, products: [Product]) {
        let existing = (try? context.fetch(FetchDescriptor<ProductCollection>())) ?? []
        guard !existing.contains(where: { !$0.isBuiltIn }) else { return }
        let day: (Int) -> Date = { Calendar.current.date(byAdding: .day, value: $0, to: .now) ?? .now }
        // Порядок выборки из базы не гарантирован: сортируем, чтобы состав демо-подборок не менялся от запуска к запуску.
        let shelf = products.filter(\.isOnShelf).sorted { $0.name < $1.name }
        guard let trip = CollectionMigration.ensureTrip(context: context) else { return }
        if trip.productUIDs.isEmpty { trip.productUIDs = shelf.prefix(4).map(\.uid) }
        let party = ProductCollection(name: L("Образ на Новый год"), eventDate: day(9), coverID: "dark-glass-flower")
        let makeup = shelf.filter { $0.zoneGroup == .makeup }
        party.productUIDs = makeup.prefix(5).map(\.uid) + shelf.filter { $0.category == .serum }.prefix(1).map(\.uid)
        if let noni = shelf.first(where: { $0.name == "Noni Energy Ampoule" }) {
            party.add([noni.uid]); trip.add([noni.uid])
        }
        context.insert(party)
        let spa = ProductCollection(name: L("Спа-вечер"), coverID: "mint-mousse")
        spa.productUIDs = shelf.filter { [.mask, .bodyScrub, .hairMask, .bodyCream, .faceOil].contains($0.category) }.prefix(4).map(\.uid)
        context.insert(spa)
        try? context.save()
    }
}
