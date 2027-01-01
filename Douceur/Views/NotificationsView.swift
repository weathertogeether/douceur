import SwiftUI
import SwiftData
import UserNotifications

/// Все напоминания: сроки годности и планы брендов. Открывается из Профиля и с полки.
struct NotificationsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var products: [Product]
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var status: UNAuthorizationStatus = .authorized
    @State private var showsPro = false

    private var expiring: [Product] {
        products
            .filter { $0.isOnShelf && ($0.daysUntilExpiry.map { $0 <= 30 } ?? false) }
            .sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    /// Средства со включённым напоминанием, которое ещё сработает.
    private var scheduled: [(Product, Date)] {
        // Без Pro система ничего не планирует: список был бы неправдой (R15-3).
        guard ProAccess.isPro else { return [] }
        return products.compactMap { p in ExpiryReminders.fireDate(for: p).map { (p, $0) } }
            .sorted { $0.1 < $1.1 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BloomSheetHeader(title: L("Напоминания")) { dismiss() }

                    if ProAccess.isPro, status == .denied {
                        permissionCard(text: L("Уведомления выключены в Настройках, напоминания не придут."),
                                       button: L("Открыть Настройки")) {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    } else if ProAccess.isPro, status == .notDetermined {
                        permissionCard(text: L("Чтобы напоминания приходили, разрешите Douceur присылать уведомления."),
                                       button: L("Разрешить напоминания")) {
                            Task {
                                if await ExpiryReminders.shared.requestPermissionIfNeeded() {
                                    ExpiryReminders.shared.scheduleSoon(context: modelContext)
                                }
                                status = await ExpiryReminders.shared.authorizationStatus()
                            }
                        }
                    }

                    if !ProAccess.isPro { proCard }

                    if ProAccess.isPro && expiring.isEmpty && scheduled.isEmpty {
                        QuietEmptyState(title: L("Напоминаний нет"),
                                        message: L("Здесь появятся сроки годности"))
                            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .padding(.top, 20)
                    }
                    if !expiring.isEmpty {
                        section(L("Скоро заканчивается срок")) {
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
                        section(L("Запланированы")) {
                            ForEach(Array(scheduled.prefix(20).enumerated()), id: \.element.0.id) { i, item in
                                if i > 0 { divider }
                                NavigationLink(destination: ProductDetailView(product: item.0)) {
                                    HStack(spacing: 12) {
                                        ProductThumb(product: item.0, size: CGSize(width: 44, height: 44), radius: 14)
                                        VStack(alignment: .leading, spacing: 0) {
                                            Text(item.0.displayName).font(.app(size: 17, weight: .semibold))
                                                .foregroundStyle(Color.bloomInk).lineLimit(1)
                                            Text("\(BloomFormat.dayMonthYear(item.1)), \(ExpiryReminders.timeText(item.1))")
                                                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                            if ExpiryReminders.fireDates(for: item.0).count > 1 {
                                                Text(L("и в день окончания срока"))
                                                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Color.bloomChevron)
                                    }
                                    .padding(.vertical, 10)
                                    .frame(minHeight: 68)
                                    .contentShape(Rectangle())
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
        .task(id: scenePhase) {
            // И при возвращении из Настроек тоже. На снимках и в UI-тестах карточку про разрешение не показываем.
            guard !ProcessInfo.processInfo.arguments.contains("-ui-testing") else { return }
            status = await ExpiryReminders.shared.authorizationStatus()
            if scenePhase == .active, ProAccess.isPro { ExpiryReminders.shared.scheduleSoon(context: modelContext) }
        }
    }

    /// Без Pro напоминания не планируются: говорим об этом прямо и даём перейти к Pro.
    private var proCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 40, height: 40)
                    .background(Color.bloomCanvas, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Напоминания о сроках входят в Pro"))
                        .font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                    Text(L("Уведомление придёт заранее и ещё раз в день окончания срока."))
                        .font(.app(size: 15))
                        .foregroundStyle(Color.bloomMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Button { showsPro = true } label: {
                Text(L("Подробнее о Pro"))
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomOnAction)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Color.bloomAction, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("reminders-pro")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.top, 20)
        .sheet(isPresented: $showsPro) { ProInfoView() }
    }

    private func permissionCard(text: String, button: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text)
                .font(.app(size: 15))
                .foregroundStyle(Color.bloomInk)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: action) {
                Text(button)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomOnAction)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(Color.bloomAction, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.top, 20)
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
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .padding(.top, 24)
    }
}
