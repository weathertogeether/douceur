import SwiftUI
import SwiftData

struct AttentionView: View {
    var openShelf: () -> Void = {}
    @Query private var products: [Product]
    @Query private var shipments: [BrandShipment]
    @Query private var notes: [DayNote]
    @State private var showAddProduct = false
    @State private var showAddNote = false
    @State private var showNotifications = false

    private var expiringSoon: [Product] {
        products
            .filter { $0.state.isActive && ($0.daysUntilExpiry.map { $0 <= 30 } ?? false) }
            .sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    private var todayNotes: [DayNote] {
        notes
            .filter { $0.day.isSameDay(as: .now) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    private var nextPlan: DayPlan? {
        let notePlans = notes
            .filter { $0.day.dayKey > Date.now.dayKey }
            .map { DayPlan(date: $0.day, title: "Запись", detail: $0.text) }
        let shipmentPlans = shipments
            .filter { ($0.deadline?.dayKey ?? .distantPast) > Date.now.dayKey }
            .map {
                DayPlan(
                    date: $0.deadline ?? .now,
                    title: $0.brandName.isEmpty ? "План бренда" : $0.brandName,
                    detail: "\(productCountTitle($0.products.count)) · \($0.status.title)"
                )
            }
        return (notePlans + shipmentPlans).sorted { $0.date < $1.date }.first
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(spacing: 0) {
                    AppHeader(
                        title: "Главная",
                        subtitle: Date.now.dayTitle,
                        addAction: { showAddProduct = true },
                        notificationAction: { showNotifications = true }
                    )
                    ScrollView {
                        VStack(spacing: 16) {
                            if expiringSoon.isEmpty {
                                CalmExpiryCard()
                            } else {
                                NavigationLink(destination: ExpiringProductsView(products: expiringSoon)) {
                                    ExpiryCard(products: Array(expiringSoon.prefix(2)), totalCount: expiringSoon.count)
                                }
                                .buttonStyle(.plain)
                            }
                            TodayCalendarCard(notes: todayNotes, addAction: { showAddNote = true })
                            NavigationLink(destination: CalendarView(initialDate: nextPlan?.date ?? .now)) {
                                UpcomingPlanCard(plan: nextPlan)
                            }
                            .buttonStyle(.plain)
                            Button(action: openShelf) {
                                HStack {
                                    Text("Моя косметичка")
                                    Spacer()
                                    Image(systemName: "arrow.right")
                                }
                            }
                            .buttonStyle(AppPrimaryButtonStyle())
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 22)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAddProduct) {
                NavigationStack { AddProductView() }
            }
            .sheet(isPresented: $showAddNote) {
                AddNoteView(initialDate: .now)
            }
            .sheet(isPresented: $showNotifications) {
                NotificationsView()
            }
        }
    }
}

private struct DayPlan {
    let date: Date
    let title: String
    let detail: String
}

private struct CalmExpiryCard: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Color.appViolet)
                .frame(width: 48, height: 48)
                .background(Color.appLavender, in: Circle())
            VStack(alignment: .leading, spacing: 6) {
                Text("Сроки под контролем")
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                Text("Нет средств, срок которых скоро закончится")
                    .font(.app(size: 12, weight: .medium))
                    .foregroundStyle(Color.appSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(minHeight: 112)
        .appCard(radius: 26)
    }
}

private struct ExpiryCard: View {
    let products: [Product]
    let totalCount: Int

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            VStack(alignment: .leading, spacing: 7) {
                Text("СРОКИ ГОДНОСТИ")
                    .font(.app(size: 10, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(Color.appSecondary)
                Text(productCountTitle(totalCount))
                    .font(.app(size: 28, weight: .bold))
                    .foregroundStyle(Color.appInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text("Скоро закончится срок годности")
                    .font(.app(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.appSecondary)
                    .lineLimit(2)
                Text(expiryCaption(products.first?.daysUntilExpiry ?? 0))
                    .font(.app(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.appViolet)
                Text("Посмотреть")
                    .font(.app(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 108, height: 35)
                    .background(Color.appInk, in: Capsule())
                    .padding(.top, 3)
            }
            Spacer(minLength: 0)
            ZStack {
                Circle()
                    .fill(.white.opacity(0.58))
                    .frame(width: 112, height: 112)
                if products.indices.contains(0) {
                    ProductPhotoView(photoData: products[0].photoData, size: 72)
                        .rotationEffect(.degrees(-5))
                        .offset(x: products.count > 1 ? -19 : 0, y: -7)
                }
                if products.indices.contains(1) {
                    ProductPhotoView(photoData: products[1].photoData, size: 67)
                        .rotationEffect(.degrees(6))
                        .offset(x: 25, y: 28)
                }
            }
            .frame(width: 117, height: 132)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 184)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.995, green: 0.985, blue: 0.99),
                            Color(red: 0.985, green: 0.921, blue: 0.919),
                            Color(red: 0.965, green: 0.94, blue: 0.99)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(.white.opacity(0.95), lineWidth: 1)
                }
                .shadow(color: .appViolet.opacity(0.05), radius: 14, y: 6)
        }
    }
}

private struct TodayCalendarCard: View {
    let notes: [DayNote]
    let addAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 11) {
                Image(systemName: "calendar")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.appViolet)
                    .frame(width: 42, height: 42)
                    .background(Color.appLavender, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(notes.isEmpty ? "На сегодня записей нет" : "Записи на сегодня")
                    .font(.app(size: 16, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
            }
            Text(notes.first?.text ?? "Добавьте заметку или посмотрите планы в календаре.")
                .font(.app(size: 12, weight: .medium))
                .foregroundStyle(Color.appSecondary)
                .lineSpacing(2)
                .lineLimit(2)
            HStack(spacing: 10) {
                NavigationLink(destination: CalendarView()) {
                    Label("Календарь", systemImage: "calendar")
                        .font(.app(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 41)
                        .background(Color.appInk, in: Capsule())
                }
                Button(action: addAction) {
                    Label("Добавить", systemImage: "plus")
                }
                .buttonStyle(AppSecondaryButtonStyle())
                .accessibilityLabel("Добавить запись")
            }
        }
        .padding(16)
        .appCard(radius: 25)
    }
}

private struct UpcomingPlanCard: View {
    let plan: DayPlan?

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Ближайший план")
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.appSecondary)
            }
            if let plan {
                HStack(spacing: 12) {
                    VStack(spacing: 1) {
                        Text("\(Calendar.current.component(.day, from: plan.date))")
                            .font(.app(size: 20, weight: .bold))
                            .foregroundStyle(Color.appInk)
                        Text(plan.date.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "ru_RU"))).uppercased())
                            .font(.app(size: 9, weight: .bold))
                            .foregroundStyle(Color.appViolet)
                    }
                    .frame(width: 50, height: 54)
                    .background(Color.appLavender, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(plan.title)
                            .font(.app(size: 13, weight: .semibold))
                            .foregroundStyle(Color.appInk)
                            .lineLimit(1)
                        Text(plan.detail)
                            .font(.app(size: 10.5, weight: .medium))
                            .foregroundStyle(Color.appSecondary)
                            .lineLimit(2)
                    }
                    Spacer()
                }
            } else {
                Text("Планов пока нет. Можно добавить запись на любой день в календаре.")
                    .font(.app(size: 12, weight: .medium))
                    .foregroundStyle(Color.appSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(minHeight: 132)
        .appCard(radius: 25)
    }
}

struct ExpiringProductsView: View {
    let products: [Product]

    var body: some View {
        List {
            ForEach(products) { product in
                NavigationLink(destination: ProductDetailView(product: product)) {
                    ProductRow(product: product)
                }
            }
        }
        .navigationTitle("Сроки годности")
        .navigationBarTitleDisplayMode(.inline)
    }
}
