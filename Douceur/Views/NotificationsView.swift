import SwiftUI
import SwiftData

struct NotificationsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var products: [Product]
    @Query private var shipments: [BrandShipment]

    private var expiring: [Product] {
        products
            .filter { $0.state.isActive && ($0.daysUntilExpiry.map { $0 <= 30 } ?? false) }
            .sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    private var upcoming: [BrandShipment] {
        shipments
            .filter { $0.hasObligation && ($0.daysUntilDeadline.map { $0 <= 30 } ?? false) }
            .sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if expiring.isEmpty && upcoming.isEmpty {
                    ContentUnavailableView(
                        "Нет напоминаний",
                        systemImage: "bell.slash",
                        description: Text("Здесь появятся сроки годности и планы брендов")
                    )
                } else {
                    List {
                        if !expiring.isEmpty {
                            Section("Сроки годности") {
                                ForEach(expiring) { product in
                                    NavigationLink(destination: ProductDetailView(product: product)) {
                                        ProductRow(product: product)
                                    }
                                }
                            }
                        }
                        if !upcoming.isEmpty {
                            Section("Планы брендов") {
                                ForEach(upcoming) { shipment in
                                    NavigationLink(destination: ShipmentDetailView(shipment: shipment)) {
                                        ShipmentRow(shipment: shipment)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Напоминания")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
