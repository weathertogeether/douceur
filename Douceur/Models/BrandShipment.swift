import Foundation
import SwiftData

/// Получение от бренда: одна посылка с продуктами и общими договорённостями.
@Model
final class BrandShipment {
    var brandName: String = ""
    var contact: String = ""
    var receivedDate: Date = Date.now

    /// false — подарок без обязательств, true — сотрудничество.
    var hasObligation: Bool = false
    var obligationDetails: String = ""
    var deadline: Date?
    var status: ShipmentStatus = ShipmentStatus.notStarted
    var publicationURL: String = ""
    var notes: String = ""

    @Relationship(deleteRule: .nullify, inverse: \Product.shipment)
    var products: [Product] = []

    init(brandName: String = "") {
        self.brandName = brandName
    }

    var daysUntilDeadline: Int? {
        guard let deadline else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: .now),
            to: calendar.startOfDay(for: deadline)
        ).day
    }
}
