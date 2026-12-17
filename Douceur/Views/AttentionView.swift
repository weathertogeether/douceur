import SwiftUI
import SwiftData

// Главная (по понравившемуся первому варианту 00-Home2) и «Сроки годности».

struct AttentionView: View {
    var openShelf: () -> Void = {}
    @Query private var products: [Product]
    @State private var showAddProduct = false
    @State private var showAddNote = false
    /// Только для проверки в симуляторе: `-screen profile` сразу открывает профиль.
    @State private var showProfile: Bool = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-screen"), i + 1 < a.count else { return false }
        return a[i + 1] == "profile"
    }()
    @AppStorage("profile-name") private var profileName = ""
    @State private var picker: QuickPick?

    private var active: [Product] { products.filter { $0.state.isActive } }
    private var refill: [Product] { Product.refillSorted(products) }

    /// Ближайший ещё не вышедший срок.
    private var nearest: Product? {
        active
            .filter { ($0.daysUntilExpiry ?? -1) >= 0 }
            .min { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    /// Истёкшие и до 30 дней, ближайшие сверху.
    private var needAttention: [Product] {
        let picked = active.filter { ($0.daysUntilExpiry ?? 99) <= 30 }
        return Array(picked.sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }.prefix(3))
    }

    private var expiredCount: Int { active.filter { ($0.daysUntilExpiry ?? 0) < 0 }.count }

    /// Вскрытые и тестируемые — то, чем пользуются.
    private var openedProducts: [Product] {
        active.filter { $0.state.impliesOpened }.sorted { a, b in
            if (a.state == .testing) != (b.state == .testing) { return a.state == .testing }
            return a.displayName < b.displayName
        }
    }

    /// Срочное: срок вышел или до конца ≤7 дней. Только тогда на аватаре коралловая точка.
    private var hasUrgent: Bool {
        active.contains { ($0.daysUntilExpiry ?? 99) <= 7 }
    }

    @State private var mood = OrbMood.current()

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.top, 8)

                    // Пустая полка — по тому, что на полке, а не по всей базе с архивом (BUG-12).
                    if active.isEmpty {
                        WelcomeCard(addAction: { showAddProduct = true })
                            .padding(.top, 24)
                        if !refill.isEmpty {
                            RefillHomeBlock(products: refill).padding(.top, 28)
                        }
                    } else {
                        NavigationLink(destination: ExpiringProductsView()) {
                            NearestExpiryTile(product: nearest, expiredCount: expiredCount)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 24)

                        quickActions.padding(.top, 24)

                        if !needAttention.isEmpty {
                            AttentionCard(products: needAttention)
                                .padding(.top, 28)
                        }

                        if !refill.isEmpty {
                            RefillHomeBlock(products: refill)
                                .padding(.top, 28)
                                .id("refill")
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
            .onAppear {
                // Только для проверки: `-home-bottom` прокручивает к блоку «Пора обновить».
                if ProcessInfo.processInfo.arguments.contains("-home-bottom") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { proxy.scrollTo("refill", anchor: .center) }
                }
            }
            }
            .scrollIndicators(.hidden)
            .background { BloomBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showProfile) { ProfileView() }
            .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                let now = OrbMood.current()
                if now != mood { withAnimation(.easeInOut) { mood = now } }
            }
            .sheet(isPresented: $showAddProduct) {
                NavigationStack { AddProductView() }
            }
            .sheet(isPresented: $showAddNote) {
                AddNoteView(initialDate: .now)
            }
            .sheet(item: $picker) { kind in
                ProductPickSheet(kind: kind,
                                 products: kind == .used ? openedProducts : active.sorted { $0.displayName < $1.displayName })
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 6) {
            Text(mood.greeting)
                .font(.app(size: 34, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            MoodOrb(mood: mood, size: 44)
            Spacer(minLength: 4)
            Button { showProfile = true } label: {
                ProfileAvatar(name: profileName)
                    .overlay(alignment: .topTrailing) {
                        if hasUrgent {
                            Circle().fill(Color.bloomCoral)
                                .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                                .frame(width: 10, height: 10).offset(x: -1, y: 1)
                                .accessibilityLabel("Требует внимания")
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Профиль")
        }
    }

    private var quickActions: some View {
        HStack(spacing: 10) {
            QuickActionButton(title: "Использовала", icon: "checkmark", tint: .peach) { picker = .used }
            QuickActionButton(title: "Закончилось", icon: "archivebox", tint: .lavender) { picker = .finished }
            QuickActionButton(title: "Заметка", icon: "doc.text", tint: .mint) { showAddNote = true }
        }
    }
}

// MARK: - Главная: блоки

private struct NearestExpiryTile: View {
    let product: Product?
    var expiredCount = 0

    var body: some View {
        ShaderTile(shader: .warm, radius: 30, padding: 0, neon: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    Text("Ближайший срок").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                    Spacer()
                    if let days = product?.daysUntilExpiry, days <= 7 {
                        ExpiryChip(tone: .soon, text: days == 0 ? "Сегодня" : "Срочно")
                    }
                }
                .frame(height: 28)

                if let product, let days = product.daysUntilExpiry {
                    HStack(alignment: .bottom, spacing: 10) {
                        DotNumber(text: "\(days)", size: days > 99 ? 54 : 70)
                        Text(days == 0 ? "сегодня" : BloomFormat.days(days))
                            .font(.app(size: 17, weight: .semibold))
                            .padding(.bottom, -3)
                    }
                    .padding(.top, 14)
                    (Text(product.displayName).font(.app(size: 17, weight: .semibold))
                     + Text(product.brand.isEmpty ? "" : " · \(product.brand)").font(.app(size: 15))
                        .foregroundColor(Color.bloomAuraText))
                        .lineLimit(1)
                        .padding(.top, 18)
                    Spacer(minLength: 12)
                    TickRuler(mark: 1 - min(Double(days) / 30, 1))
                } else if expiredCount > 0 {
                    // Впереди сроков нет, но есть вышедшие — так и говорим.
                    HStack(alignment: .bottom, spacing: 10) {
                        DotNumber(text: "\(expiredCount)", size: 70)
                        Text("срок вышел").font(.app(size: 17, weight: .semibold)).padding(.bottom, -3)
                    }
                    .padding(.top, 14)
                    Text("Пора разобрать").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                        .padding(.top, 18)
                    Spacer(minLength: 12)
                    TickRuler(mark: 1)
                } else {
                    Text("Сроков рядом нет")
                        .font(.app(size: 17, weight: .semibold))
                        .padding(.top, 20)
                    Spacer(minLength: 12)
                    TickRuler(mark: 0)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 18)
            .frame(height: 224, alignment: .top)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Открыть все сроки")
    }

    private var accessibilityText: String {
        if product == nil, expiredCount > 0 { return "Срок вышел у \(BloomFormat.products(expiredCount))" }
        guard let product, let days = product.daysUntilExpiry else { return "Сроков рядом нет" }
        return "Ближайший срок: через \(days) \(BloomFormat.days(days)), \(product.displayName)"
    }
}

private struct QuickActionButton: View {
    let title: String
    let icon: String
    let tint: BloomTint
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                SoftIcon(systemName: icon, tint: tint, size: 36)
                Text(title)
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 84)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .bloomCardShadow()
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// Короткий текст срока для строк: «5 дн», «Сегодня», «Срок вышел».
func bloomDaysText(_ p: Product) -> String {
    guard let d = p.daysUntilExpiry else { return "" }
    if d < 0 { return "Срок вышел" }
    if d == 0 { return "Сегодня" }
    return "\(d) дн"
}

/// Строка средства в белой карточке: фото-место 44, название, бренд, чип.
struct BloomProductLine: View {
    let product: Product
    var body: some View {
        HStack(spacing: 14) {
            ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(product.displayName)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                if !product.brand.isEmpty {
                    Text(product.brand).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            ExpiryChip(tone: product.expiryTone, text: bloomDaysText(product))
        }
        .frame(minHeight: 68)
        .contentShape(Rectangle())
    }
}

private struct AttentionCard: View {
    let products: [Product]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Требуют внимания")
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink(destination: ExpiringProductsView()) {
                    Text("Все")
                        .font(.app(size: 15))
                        .foregroundStyle(Color.bloomMuted)
                        .frame(minWidth: 44, minHeight: 32, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Все сроки")
            }
            VStack(spacing: 0) {
                ForEach(Array(products.enumerated()), id: \.element.id) { i, p in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                    NavigationLink(destination: ProductDetailView(product: p)) {
                        BloomProductLine(product: p)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
    }
}

/// Выбор средства для быстрых действий главной.
private enum QuickPick: String, Identifiable {
    case used, finished
    var id: String { rawValue }
}

private struct ProductPickSheet: View {
    let kind: QuickPick
    let products: [Product]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if products.isEmpty {
                        Text(kind == .used ? "Нет открытых средств" : "Полка пуста")
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }
                    ForEach(Array(products.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                        Button { pick(p) } label: {
                            HStack(spacing: 12) {
                                ProductThumb(product: p, size: CGSize(width: 44, height: 44), radius: 14)
                                Text(p.displayName)
                                    .font(.app(size: 17, weight: .semibold))
                                    .foregroundStyle(Color.bloomInk)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                if kind == .used, p.usedToday {
                                    Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Color.bloomInk)
                                }
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(kind == .used && p.usedToday ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .background { BloomBackground() }
            .navigationTitle(kind == .used ? "Использовала" : "Закончилось")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private func pick(_ p: Product) {
        switch kind {
        case .used:
            p.lastUsedAt = .now
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .finished:
            // «Закончилось» → «Обновить»: купить снова одним нажатием, иначе через срок — в архив.
            withAnimation(.snappy) { p.finishWithUndo() }
            try? modelContext.save()
            let total = ((try? modelContext.fetch(FetchDescriptor<Product>())) ?? []).filter { !$0.isOnShelf }.count
            CelebrationCenter.shared.archived(total: total)
        }
        dismiss()
    }
}

private struct WelcomeCard: View {
    let addAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            TravelOrb(size: 92)
                .frame(maxWidth: .infinity)
                .frame(height: 120)
            Text("Полка пока пуста")
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
            Button("Добавить средство", action: addAction)
                .buttonStyle(BloomPrimaryButtonStyle())
        }
        .bloomCard(radius: 28, padding: 20)
    }
}

// MARK: - Сроки годности

struct ExpiringProductsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var allProducts: [Product]
    @State private var showNotifications = false

    init() {}
    /// Совместимость со старым вызовом: список всё равно берётся из базы.
    init(products: [Product]) {}

    private var active: [Product] { allProducts.filter { $0.state.isActive } }

    private func byDays(_ items: [Product]) -> [Product] {
        items.sorted { ($0.daysUntilExpiry ?? 0) < ($1.daysUntilExpiry ?? 0) }
    }

    private var thisWeek: [Product] {
        byDays(active.filter { guard let d = $0.daysUntilExpiry else { return false }; return d >= 0 && d <= 7 })
    }
    private var thisMonth: [Product] {
        byDays(active.filter { guard let d = $0.daysUntilExpiry else { return false }; return d > 7 && d <= 30 })
    }
    /// Сначала недавно вышедшие.
    private var overdue: [Product] {
        byDays(active.filter { ($0.daysUntilExpiry ?? 0) < 0 }).reversed()
    }
    private var soon: [Product] { thisWeek + thisMonth }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: "Назад") { dismiss() }
                    Spacer()
                    RoundIconButton(systemName: "bell", label: "Напоминания") { showNotifications = true }
                }
                .padding(.top, 4)
                Text("Сроки годности")
                    .font(.app(size: 34, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 16)

                summary.padding(.top, 20)

                if !thisWeek.isEmpty { group("Эта неделя", thisWeek, row: plainRow) }
                if !thisMonth.isEmpty { group("В этом месяце", thisMonth, row: plainRow) }
                if !overdue.isEmpty { group("Пора разобрать", overdue, row: overdueRow) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BloomInsets.tabBar)
        }
        .scrollIndicators(.hidden)
        .background { BloomBackground() }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showNotifications) { NotificationsView() }
    }

    private var summary: some View {
        ShaderTile(shader: .warm, radius: 30, padding: 0, neon: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Скоро истекают").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                    Spacer()
                    if !thisWeek.isEmpty { ExpiryChip(tone: .soon, text: "\(thisWeek.count) на неделе") }
                }
                .frame(height: 28)
                if soon.isEmpty {
                    Text("Ближайший месяц чисто")
                        .font(.app(size: 17, weight: .semibold))
                        .padding(.top, 20)
                } else {
                    HStack(alignment: .bottom, spacing: 10) {
                        DotNumber(text: "\(soon.count)", size: 56)
                        Text(BloomFormat.plural(soon.count, "средство", "средства", "средств"))
                            .font(.app(size: 17, weight: .semibold))
                            .padding(.bottom, -3)
                    }
                    .padding(.top, 12)
                    if let date = soon.first?.effectiveExpiry {
                        Text("ближайшее — \(BloomFormat.dayMonth(date))")
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomAuraText)
                            .lineLimit(1)
                            .padding(.top, 12)
                    }
                }
                Spacer(minLength: 12)
                TickRuler(mark: nearestMark)
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 18)
            .frame(height: 196, alignment: .topLeading)
        }
        .accessibilityElement(children: .combine)
    }

    private var nearestMark: Double {
        guard let d = soon.first?.daysUntilExpiry else { return 0 }
        return 1 - min(Double(d) / 30, 1)
    }

    private func group<Row: View>(_ title: String, _ items: [Product], row: @escaping (Product) -> Row) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, p in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                    row(p)
                }
            }
            .padding(.horizontal, 16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
        .padding(.top, 28)
    }

    private func plainRow(_ p: Product) -> some View {
        NavigationLink(destination: ProductDetailView(product: p)) {
            BloomProductLine(product: p)
        }
        .buttonStyle(.plain)
    }

    private func overdueRow(_ p: Product) -> some View {
        HStack(spacing: 12) {
            NavigationLink(destination: ProductDetailView(product: p)) {
                HStack(spacing: 14) {
                    ProductThumb(product: p, size: CGSize(width: 44, height: 44), radius: 14)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(1)
                        Text(p.effectiveExpiry.map { "Срок вышел \(BloomFormat.dayMonthShort($0))" } ?? "Срок вышел")
                            .font(.app(size: 15)).foregroundStyle(Color.bloomExpText).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                Button("Закончилось", systemImage: "checkmark.circle") { finish(p) }
                Button("Выбросила", systemImage: "trash") { discard(p) }
            } label: {
                Text("Убрать")
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background(Color.bloomInk, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Убрать \(p.displayName)")
        }
        .frame(minHeight: 68)
    }

    private func finish(_ p: Product) {
        withAnimation(.snappy) { p.finishWithUndo() }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func discard(_ p: Product) {
        withAnimation(.snappy) { p.discardWithUndo() }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
