import Foundation
import SwiftData

@Model
final class Product {
    var name: String = ""
    var brand: String = ""
    var brandKey: String = ""
    var category: ProductCategory = ProductCategory.other
    var hasCategory: Bool = false
    var customCategoryID: String = ""
    var source: ProductSource = ProductSource.bought
    var state: ProductState = ProductState.closed
    var attitude: Attitude = Attitude.undecided

    @Attribute(.externalStorage)
    var photoData: Data?

    var purchaseDate: Date?
    var openingDate: Date?
    var expiryDate: Date?
    var paoMonths: Int = 0
    var lastUsedAt: Date?

    var rating: Int = 0
    var reviewText: String = ""
    var storageLocation: String = ""
    var tags: [String] = []
    var quantity: Int = 1

    var isFavorite: Bool = false
    var isBrandGift: Bool = false
    var needsReview: Bool = false
    var isDisliked: Bool = false
    var customBadgeIDs: [String] = []
    var migrationVersion: Int = 1

    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \ProductMetric.product)
    var metricRatings: [ProductMetric]? = []

    var shipment: BrandShipment?

    init(name: String = "", brand: String = "") {
        self.name = name
        self.brand = brand
        self.brandKey = Brand.key(for: brand)
    }

    var displayName: String {
        name.isEmpty ? "Без названия" : name
    }

    var isNew: Bool {
        Date.now < newUntil
    }

    var newUntil: Date {
        Calendar.current.date(byAdding: .day, value: 7, to: createdAt) ?? createdAt
    }

    var isOpened: Bool {
        openingDate != nil || state.impliesOpened
    }

    var paoExpiryDate: Date? {
        guard let openingDate, paoMonths > 0 else { return nil }
        return Calendar.current.date(byAdding: .month, value: paoMonths, to: openingDate)
    }

    var effectiveExpiry: Date? {
        [expiryDate, paoExpiryDate].compactMap { $0 }.min()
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

    func metricValue(for key: String) -> Int {
        metricRatings?.first { $0.key == key }?.value ?? 0
    }

    func setMetric(_ key: String, value: Int, context: ModelContext) {
        if let existing = metricRatings?.first(where: { $0.key == key }) {
            if value == 0 {
                metricRatings?.removeAll { $0.persistentModelID == existing.persistentModelID }
                context.delete(existing)
            } else {
                existing.value = value
            }
            return
        }
        guard value > 0 else { return }
        let rating = ProductMetric(key: key, value: value, product: self)
        metricRatings?.append(rating)
        context.insert(rating)
    }

    func setOpened(_ opened: Bool, date: Date = .now) {
        if opened {
            if openingDate == nil { openingDate = date }
            if state != .testing && state != .permanentCare {
                state = .open
            }
        } else {
            openingDate = nil
            if state.impliesOpened { state = .closed }
        }
    }

    func changeState(to newState: ProductState) {
        state = newState
        if newState.impliesOpened {
            if openingDate == nil { openingDate = .now }
        } else if newState == .closed || newState == .awaitingTesting {
            openingDate = nil
        }
    }

    func duplicate() -> Product {
        let copy = Product(name: name, brand: brand)
        copy.category = category
        copy.hasCategory = hasCategory
        copy.customCategoryID = customCategoryID
        copy.source = source
        copy.state = state
        copy.photoData = photoData
        copy.purchaseDate = purchaseDate
        copy.openingDate = openingDate
        copy.expiryDate = expiryDate
        copy.paoMonths = paoMonths
        copy.rating = rating
        copy.reviewText = reviewText
        copy.storageLocation = storageLocation
        copy.tags = tags
        copy.isFavorite = isFavorite
        copy.isBrandGift = isBrandGift
        copy.needsReview = needsReview
        copy.isDisliked = isDisliked
        copy.customBadgeIDs = customBadgeIDs
        copy.shipment = shipment
        for rating in metricRatings ?? [] {
            let ratingCopy = ProductMetric(key: rating.key, value: rating.value, product: copy)
            copy.metricRatings?.append(ratingCopy)
        }
        return copy
    }
}
