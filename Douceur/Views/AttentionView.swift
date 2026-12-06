import SwiftUI
import SwiftData

/// Главный экран: что требует внимания прямо сейчас.
struct AttentionView: View {
    @Query private var products: [Product]
    @Query private var shipments: [BrandShipment]

    private var expiringSoon: [Product] {
        products
            .filter { $0.state.isActive && ($0.daysUntilExpiry.map { $0 <= 30 } ?? false) }
            .sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    private var awaitingTesting: [Product] {
        products.filter { $0.state == .awaitingTesting }
    }

    private var unusedLong: [Product] {
        let threshold = Calendar.current.date(byAdding: .day, value: -60, to: .now) ?? .now
        return products.filter { product in
            guard product.state == .inUse else { return false }
            let lastUse = product.lastUsedAt ?? product.openingDate
            return (lastUse ?? .distantPast) < threshold
        }
    }

    private var urgentShipments: [BrandShipment] {
        shipments.filter { shipment in
            guard shipment.hasObligation, shipment.status != .published,
                  let days = shipment.daysUntilDeadline else { return false }
            return days <= 14
        }
    }

    private var isEmpty: Bool {
        expiringSoon.isEmpty && awaitingTesting.isEmpty && unusedLong.isEmpty && urgentShipments.isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                if isEmpty {
                    ContentUnavailableView(
                        "Всё под контролем",
                        systemImage: "checkmark.circle",
                        description: Text("Нет продуктов, требующих внимания")
                    )
                } else {
                    List {
                        if !expiringSoon.isEmpty {
                            Section("Сроки годности") {
                                ForEach(expiringSoon) { product in
                                    NavigationLink(destination: ProductDetailView(product: product)) {
                                        ProductRow(product: product)
                                    }
                                }
                            }
                        }
                        if !awaitingTesting.isEmpty {
                            Section("Ждут тестирования (\(awaitingTesting.count))") {
                                ForEach(awaitingTesting) { product in
                                    NavigationLink(destination: ProductDetailView(product: product)) {
                                        ProductRow(product: product)
                                    }
                                }
                            }
                        }
                        if !unusedLong.isEmpty {
                            Section("Давно не использовались") {
                                ForEach(unusedLong) { product in
                                    NavigationLink(destination: ProductDetailView(product: product)) {
                                        ProductRow(product: product)
                                    }
                                }
                            }
                        }
                        if !urgentShipments.isEmpty {
                            Section("Дедлайны по отзывам") {
                                ForEach(urgentShipments) { shipment in
                                    NavigationLink(destination: ShipmentDetailView(shipment: shipment)) {
                                        ShipmentRow(shipment: shipment)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Требует внимания")
        }
    }
}
