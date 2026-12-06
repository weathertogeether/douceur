import SwiftUI
import SwiftData

/// Список получений от брендов.
struct ShipmentsView: View {
    @Query(sort: \BrandShipment.receivedDate, order: .reverse) private var shipments: [BrandShipment]
    @State private var showAdd = false

    var body: some View {
        NavigationStack {
            Group {
                if shipments.isEmpty {
                    ContentUnavailableView(
                        "Пока нет получений",
                        systemImage: "shippingbox",
                        description: Text("Здесь появятся посылки и продукты от брендов")
                    )
                } else {
                    List {
                        ForEach(shipments) { shipment in
                            NavigationLink(destination: ShipmentDetailView(shipment: shipment)) {
                                ShipmentRow(shipment: shipment)
                            }
                        }
                    }
                }
            }
            .navigationTitle("От брендов")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Добавить получение", systemImage: "plus") { showAdd = true }
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack { AddShipmentView() }
            }
        }
    }
}

struct ShipmentRow: View {
    let shipment: BrandShipment

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(shipment.brandName.isEmpty ? "Бренд" : shipment.brandName)
                    .font(.headline)
                Spacer()
                if shipment.hasObligation {
                    Text(shipment.status.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 12) {
                Label("\(shipment.products.count)", systemImage: "cube.box")
                if shipment.hasObligation {
                    if let days = shipment.daysUntilDeadline {
                        Label(days < 0 ? "дедлайн прошёл" : "осталось \(days) дн.", systemImage: "calendar.badge.clock")
                            .foregroundStyle(days <= 7 ? .red : .secondary)
                    } else {
                        Label("есть обязательства", systemImage: "checklist")
                    }
                } else {
                    Label("подарок без обязательств", systemImage: "gift")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
