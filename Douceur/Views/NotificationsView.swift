import SwiftUI
import SwiftData

/// Все напоминания: сроки годности и планы брендов. Открывается из Профиля и с полки.
struct NotificationsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var products: [Product]
    @Query private var shipments: [BrandShipment]

    private var expiring: [Product] {
        products
            .filter { $0.isOnShelf && ($0.daysUntilExpiry.map { $0 <= 30 } ?? false) }
            .sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    /// Средства со включённым напоминанием, которое ещё сработает.
    private var scheduled: [(Product, Date)] {
        products.compactMap { p in ExpiryReminders.fireDate(for: p).map { (p, $0) } }
            .sorted { $0.1 < $1.1 }
    }

    private var upcoming: [BrandShipment] {
        shipments
            .filter { $0.hasObligation && ($0.daysUntilDeadline.map { $0 <= 30 } ?? false) }
            .sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BloomSheetHeader(title: "Напоминания") { dismiss() }

                    if expiring.isEmpty && upcoming.isEmpty && scheduled.isEmpty {
                        QuietEmptyState(title: "Напоминаний нет",
                                        message: "Здесь появятся сроки годности и планы по сотрудничеству с брендами")
                            .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .padding(.top, 20)
                    }
                    if !expiring.isEmpty {
                        section("Скоро заканчивается срок") {
                            ForEach(Array(expiring.enumerated()), id: \.element.id) { i, product in
                                if i > 0 { divider }
                                NavigationLink(destination: ProductDetailView(product: product)) {
                                    BloomProductLine(product: product)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !scheduled.isEmpty {
                        section("Запланированы") {
                            ForEach(Array(scheduled.prefix(20).enumerated()), id: \.element.0.id) { i, item in
                                if i > 0 { divider }
                                NavigationLink(destination: ProductDetailView(product: item.0)) {
                                    HStack(spacing: 12) {
                                        ProductThumb(product: item.0, size: CGSize(width: 44, height: 44), radius: 14)
                                        VStack(alignment: .leading, spacing: 0) {
                                            Text(item.0.displayName).font(.app(size: 17, weight: .semibold))
                                                .foregroundStyle(Color.bloomInk).lineLimit(1)
                                            Text("\(BloomFormat.dayMonthYear(item.1)), \(String(format: "%02d:00", item.0.reminderHour))")
                                                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                        }
                                        Spacer(minLength: 8)
                                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Color.bloomChevron)
                                    }
                                    .frame(minHeight: 68)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !upcoming.isEmpty {
                        section("Планы брендов") {
                            ForEach(Array(upcoming.enumerated()), id: \.element.id) { i, shipment in
                                if i > 0 { divider }
                                NavigationLink(destination: ShipmentDetailView(shipment: shipment)) {
                                    ShipmentRow(shipment: shipment).padding(.vertical, 12)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
            .background(Color.bloomCanvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDragIndicator(.visible)
    }

    private var divider: some View { Rectangle().fill(Color.bloomLine).frame(height: 1) }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content() }
                .padding(.horizontal, 16)
                .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .padding(.top, 24)
    }
}
