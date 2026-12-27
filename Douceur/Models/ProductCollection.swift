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
    /// Готовая обложка (`CollectionCover.id`), `CollectionCover.customID` для своего фото
    /// или `CollectionCover.autoStarsID`: звёзды по теме (светлые днём, тёмные ночью).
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
        if days < 0 { return "прошло" }
        if days == 0 { return "сегодня" }
        if days == 1 { return "завтра" }
        return "через \(days) дн"
    }

    /// Подпись в списках: «6 средств · через 9 дн».
    func caption(count: Int) -> String {
        [BloomFormat.products(count), eventChipText].compactMap { $0 }.joined(separator: " · ")
    }

    /// Обложка «звёзды по теме»: какая именно показана, зависит от цветовой схемы.
    var usesAutoCover: Bool { coverID == CollectionCover.autoStarsID }

    /// Готовая обложка для этой цветовой схемы. У авто-обложки светлые или тёмные звёзды.
    func cover(for scheme: ColorScheme) -> CollectionCover { CollectionCover.find(coverID, for: scheme) }

    /// Картинка обложки: своё фото, иначе готовая из набора.
    func coverImage(for scheme: ColorScheme) -> UIImage? {
        if coverID == CollectionCover.customID, let data = customCoverData, let image = UIImage(data: data) { return image }
        return cover(for: scheme).image
    }

    /// Тёмная ли обложка: от этого зависит цвет времени и значков в строке состояния.
    func coverIsDark(for scheme: ColorScheme) -> Bool {
        if coverID == CollectionCover.customID, let data = customCoverData {
            return CollectionCover.isDark(photo: data)
        }
        return cover(for: scheme).isDark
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
    /// Особая обложка встроенной «Поездки»: в светлой теме `stars-light`, в тёмной `dark-stars`.
    /// В выборе обложки отдельной плиткой не показывается; ручной выбор записывает обычный id.
    static let autoStarsID = "auto-stars"
    static let autoStarsLightID = "stars-light"
    static let autoStarsDarkID = "dark-stars"

    /// Настоящий id готовой обложки: авто-обложка превращается в звёзды по теме.
    static func resolvedID(_ id: String, for scheme: ColorScheme) -> String {
        guard id == autoStarsID else { return id }
        return scheme == .dark ? autoStarsDarkID : autoStarsLightID
    }

    static func find(_ id: String, for scheme: ColorScheme) -> CollectionCover {
        find(resolvedID(id, for: scheme))
    }

    static let light: [CollectionCover] = [
        .init(id: "aqua-gel", isDark: false, title: "Аква-гель"),
        .init(id: "cream", isDark: false, title: "Розовый крем"),
        .init(id: "periwinkle-serum", isDark: false, title: "Голубая сыворотка"),
        .init(id: "mint-mousse", isDark: false, title: "Мятный мусс"),
        .init(id: "duo-gel-cream", isDark: false, title: "Гель и крем"),
        .init(id: "lavender-balm", isDark: false, title: "Лавандовый бальзам"),
        .init(id: "foundation", isDark: false, title: "Тональные оттенки"),
        .init(id: "lipstick", isDark: false, title: "Помада"),
        .init(id: "lip-gloss", isDark: false, title: "Блеск для губ"),
        .init(id: "stars-light", isDark: false, title: "Светлое небо со звёздами"),
    ]

    static let dark: [CollectionCover] = [
        .init(id: "dark-glass-flower", isDark: true, title: "Стеклянный цветок"),
        .init(id: "dark-flowers", isDark: true, title: "Цветы на тёмном"),
        .init(id: "dark-chrome-butterflies", isDark: true, title: "Бабочки"),
        .init(id: "dark-stars", isDark: true, title: "Ночное небо"),
        .init(id: "dark-newyear-ornaments", isDark: true, title: "Ёлочные шары"),
        .init(id: "dark-newyear-bunnies", isDark: true, title: "Новогодние зайцы"),
    ]

    static let all = light + dark

    static func find(_ id: String) -> CollectionCover {
        all.first { $0.id == id } ?? light[0]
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
    /// Флаг «обложка "Поездки" уже переведена на звёзды по теме».
    static let autoCoverFlag = "trip-auto-cover-migrated"

    /// Встроенная «Поездка»: создаётся один раз при запуске, в неё переносятся средства с прежней отметкой.
    @discardableResult
    static func ensureTrip(context: ModelContext) -> ProductCollection? {
        let all = (try? context.fetch(FetchDescriptor<ProductCollection>())) ?? []
        let defaults = UserDefaults.standard
        if let existing = all.first(where: \.isBuiltIn) {
            // Один раз для уже установленных: прежний «Аква-гель» по умолчанию меняем на звёзды по теме.
            // Если обложку выбирали вручную, не трогаем.
            if !defaults.bool(forKey: autoCoverFlag) {
                if existing.coverID == CollectionCover.defaultID {
                    existing.coverID = CollectionCover.autoStarsID
                    try? context.save()
                }
                defaults.set(true, forKey: autoCoverFlag)
            }
            return existing
        }
        let trip = ProductCollection(name: "Поездка", coverID: CollectionCover.autoStarsID, isBuiltIn: true)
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
        let party = ProductCollection(name: "Образ на Новый год", eventDate: day(9), coverID: "dark-glass-flower")
        let makeup = shelf.filter { $0.zoneGroup == .makeup }
        party.productUIDs = makeup.prefix(5).map(\.uid) + shelf.filter { $0.category == .serum }.prefix(1).map(\.uid)
        if let noni = shelf.first(where: { $0.name == "Noni Energy Ampoule" }) {
            party.add([noni.uid]); trip.add([noni.uid])
        }
        context.insert(party)
        let spa = ProductCollection(name: "Спа-вечер", coverID: "mint-mousse")
        spa.productUIDs = shelf.filter { [.mask, .bodyScrub, .hairMask, .bodyCream, .faceOil].contains($0.category) }.prefix(4).map(\.uid)
        context.insert(spa)
        try? context.save()
    }
}
