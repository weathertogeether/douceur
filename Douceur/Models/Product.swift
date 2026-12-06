import Foundation
import SwiftData

@Model
final class Product {
    var name: String = ""
    var brand: String = ""
    var category: ProductCategory = ProductCategory.other
    var source: ProductSource = ProductSource.bought
    var state: ProductState = ProductState.purchased
    var attitude: Attitude = Attitude.undecided

    @Attribute(.externalStorage)
    var photoData: Data?

    var purchaseDate: Date?
    var openingDate: Date?
    var expiryDate: Date?
    /// Срок годности после вскрытия в месяцах (PAO). 0 — не указан.
    var paoMonths: Int = 0
    var lastUsedAt: Date?

    /// Оценка от 0 (нет) до 5 звёзд.
    var rating: Int = 0
    var reviewText: String = ""
    var tags: [String] = []
    var quantity: Int = 1

    var createdAt: Date = Date.now

    var shipment: BrandShipment?

    init(name: String = "", brand: String = "") {
        self.name = name
        self.brand = brand
    }

    /// Реальный срок годности: минимум из общего срока и «после вскрытия».
    var effectiveExpiry: Date? {
        var dates: [Date] = []
        if let expiryDate {
            dates.append(expiryDate)
        }
        if let openingDate, paoMonths > 0,
           let paoDate = Calendar.current.date(byAdding: .month, value: paoMonths, to: openingDate) {
            dates.append(paoDate)
        }
        return dates.min()
    }

    var daysUntilExpiry: Int? {
        guard let effectiveExpiry else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: .now),
            to: calendar.startOfDay(for: effectiveExpiry)
        ).day
    }
}
