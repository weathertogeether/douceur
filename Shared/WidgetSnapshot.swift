import Foundation

/// Что приложение передаёт виджету: ближайшие сроки и есть ли Pro.
/// Лежит файлом в общей папке приложения и виджета; виджет сам базу не читает.
struct WidgetSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable, Identifiable {
        var uid: String
        var name: String
        var brand: String
        /// День, когда срок выходит (учтён и срок после вскрытия).
        var expiry: Date
        var id: String { uid }

        /// Дней до конца срока, как считает приложение: по календарным дням. Отрицательное, если срок вышел.
        func days(now: Date, calendar: Calendar = .current) -> Int {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: expiry)).day ?? 0
        }
    }

    var updatedAt: Date = .now
    var isPro = false
    /// Активные средства со сроком, ближайшие первыми. Не больше `limit`.
    var items: [Item] = []

    static let limit = 12
    static let group = "group.com.douceur.app"
    static let kind = "DouceurExpiryWidget"
    private static let fileName = "widget-snapshot.json"
    static let spunFileName = "widget-spun.png"
    /// Грустный Спун: на полке есть средство с вышедшим сроком.
    static let spunSadFileName = "widget-spun-sad.png"

    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }

    static func load() -> WidgetSnapshot? {
        guard let url = folder?.appendingPathComponent(fileName), let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    /// Возвращает false, если общей папки нет (например, в тестах без подписи).
    @discardableResult
    func save() -> Bool {
        guard let url = Self.folder?.appendingPathComponent(Self.fileName) else { return false }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(self) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    /// Что показывать в этот день: главное средство и список под ним.
    /// Как на главной: если есть просроченные, главное – вышедшее последним; иначе ближайшее.
    func board(now: Date, calendar: Calendar = .current) -> (hero: Item?, rest: [Item]) {
        let sorted = items.sorted { $0.expiry < $1.expiry }
        let expired = sorted.filter { $0.days(now: now, calendar: calendar) < 0 }
        let upcoming = sorted.filter { $0.days(now: now, calendar: calendar) >= 0 }
        guard let hero = expired.last ?? upcoming.first else { return (nil, []) }
        let rest = (expired.dropLast().reversed() + upcoming).filter { $0.uid != hero.uid }
        return (hero, Array(rest))
    }

    static func daysWord(_ n: Int) -> String {
        let a = abs(n) % 100, b = abs(n) % 10
        if a >= 11 && a <= 14 { return L("дней") }
        if b == 1 { return L("день") }
        if b >= 2 && b <= 4 { return L("дня") }
        return L("дней")
    }
}
