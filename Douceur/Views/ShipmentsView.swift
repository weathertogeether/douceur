import SwiftUI
import SwiftData

struct ShipmentsView: View {
    @Query(sort: \BrandShipment.receivedDate, order: .reverse) private var shipments: [BrandShipment]
    @State private var showAdd = false
    @State private var showNotifications = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(spacing: 0) {
                    AppHeader(
                        title: L("Бренды"),
                        subtitle: L("Получения и планы"),
                        addLabel: L("Добавить получение"),
                        addAction: { showAdd = true },
                        notificationAction: { showNotifications = true }
                    )
                    ScrollView {
                        if shipments.isEmpty {
                            ContentUnavailableView(
                                L("Пока нет получений"),
                                systemImage: "shippingbox",
                                description: Text(L("Здесь появятся посылки и продукты от брендов"))
                            )
                            .frame(minHeight: 420)
                        } else {
                            VStack(spacing: 12) {
                                ForEach(shipments) { shipment in
                                    NavigationLink(destination: ShipmentDetailView(shipment: shipment)) {
                                        ShipmentRow(shipment: shipment)
                                            .padding(16)
                                            .appCard()
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 22)
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAdd) {
                NavigationStack { AddShipmentView() }
            }
            .sheet(isPresented: $showNotifications) {
                NotificationsView()
            }
        }
    }
}

struct ShipmentRow: View {
    let shipment: BrandShipment

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(shipment.brandName.isEmpty ? L("Бренд") : shipment.brandName)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                Spacer()
                if shipment.hasObligation {
                    Text(shipment.status.title)
                        .font(.app(size: 11, weight: .medium))
                        .foregroundStyle(Color.appViolet)
                }
            }
            HStack(spacing: 12) {
                Label("\(shipment.products.count)", systemImage: "cube.box")
                if shipment.hasObligation {
                    if let days = shipment.daysUntilDeadline {
                        Label(days < 0 ? L("дедлайн прошёл") : L("осталось \(days) дн."), systemImage: "calendar.badge.clock")
                    } else {
                        Label(L("есть обязательства"), systemImage: "checklist")
                    }
                } else {
                    Label(L("подарок без обязательств"), systemImage: "gift")
                }
            }
            .font(.app(size: 11))
            .foregroundStyle(Color.appSecondary)
        }
    }
}
