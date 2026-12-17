import SwiftUI
import SwiftData

/// Карточка средства (макет 04-Card2).
struct ProductDetailView: View {
    @Query private var customCategories: [CustomCategory]
    @Query private var customBadges: [CustomBadge]
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showsDeleteConfirmation = false
    @State private var showsDuplicateConfirmation = false
    @State private var shareImage: Image?
    @FocusState private var focusedField: Field?

    private enum Field { case location, note }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                photo.padding(.top, -14)
                titleBlock.padding(.top, 8)
                statusSegmented
                tiles
                mainCard
                extraCard
                datesCard
                marksCard
                metricsCard
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(BloomBackground())
        .safeAreaInset(edge: .bottom, spacing: 0) { usedTodayButton }
        .toolbar(.hidden, for: .navigationBar)
        .simultaneousGesture(edgeSwipeBack)
        .onAppear { renderShareImage() }
        .onChange(of: product.openingDate) { _, date in
            if date != nil {
                if !product.state.impliesOpened { product.state = .open }
            } else if product.state.impliesOpened {
                product.state = .closed
            }
        }
        .alert("Копия создана", isPresented: $showsDuplicateConfirmation) {
            Button("Готово") {}
        } message: {
            Text("Теперь это отдельная карточка: сроки, значки и оценки можно менять независимо.")
        }
        .alert("Удалить средство?", isPresented: $showsDeleteConfirmation) {
            Button("Удалить", role: .destructive) {
                modelContext.delete(product)
                dismiss()
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    // MARK: - Шапка

    private var header: some View {
        HStack(spacing: 12) {
            RoundIconButton(systemName: "chevron.left", label: "Назад") { dismiss() }
            Spacer(minLength: 0)
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { product.isFavorite.toggle() }
                Haptics.soft()
            } label: {
                RoundIconLabel(systemName: product.isFavorite ? "heart.fill" : "heart",
                               color: product.isFavorite ? Color(hex: 0xE5487F) : .bloomInk)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Любимое")
            .accessibilityValue(product.isFavorite ? "да" : "нет")
            moreMenu
        }
        .padding(.top, 4)
    }

    private var moreMenu: some View {
        Menu {
            Menu {
                ForEach(ProductState.selectableCases) { status in
                    Button {
                        setState(status)
                    } label: {
                        if product.state == status {
                            Label(status.title, systemImage: "checkmark")
                        } else {
                            Label(status.title, systemImage: status.systemImage)
                        }
                    }
                }
            } label: {
                Label("Статус: \(product.state.title)", systemImage: product.state.systemImage)
            }
            Button {
                duplicate()
            } label: {
                Label("Дублировать", systemImage: "doc.on.doc")
            }
            Button {
                product.isDisliked.toggle()
            } label: {
                Label(product.isDisliked ? "Убрать «Не понравилось»" : "Не понравилось",
                      systemImage: product.isDisliked ? "hand.thumbsdown.fill" : "hand.thumbsdown")
            }
            if let shareImage {
                ShareLink(item: shareImage, preview: SharePreview(product.displayName, image: shareImage)) {
                    Label("Поделиться", systemImage: "square.and.arrow.up")
                }
            }
            Divider()
            Button(role: .destructive) {
                showsDeleteConfirmation = true
            } label: {
                Label("Удалить средство", systemImage: "trash")
            }
        } label: {
            RoundIconLabel(systemName: "ellipsis")
        }
        .accessibilityLabel("Ещё")
    }

    // MARK: - Фото и название

    /// Фото на белой плитке, без цветной ауры вокруг.
    private var photo: some View {
        ProductThumb(product: product, size: CGSize(width: 130, height: 140), radius: 32)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .bloomCardShadow()
            .frame(maxWidth: .infinity)
    }

    private var titleBlock: some View {
        VStack(spacing: 2) {
            Text(product.displayName)
                .font(.app(size: 28, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(([product.brand, categoryTitle.lowercased()] + (product.quantity > 1 ? ["\(product.quantity) шт."] : []))
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.app(size: 15))
                .foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var categoryTitle: String {
        customCategories.first { $0.id == product.customCategoryID }?.title
            ?? (product.hasCategory ? product.category.title : "Средство")
    }

    // MARK: - Статус

    private enum Phase: Hashable { case new, open, finished }

    private var currentPhase: Phase {
        switch product.state {
        case .archived, .finished, .gone: .finished
        default: product.state.impliesOpened ? .open : .new
        }
    }

    private var phase: Binding<Phase> {
        Binding(
            get: { currentPhase },
            set: { newValue in
                guard newValue != currentPhase else { return }
                switch newValue {
                case .new: setState(.closed)
                case .open: setState(.open)
                case .finished: setState(.archived)
                }
            }
        )
    }

    private var statusSegmented: some View {
        BloomSegmented(options: [(Phase.new, "Новое"), (.open, "Открыто"), (.finished, "Закончилось")],
                       selection: phase)
    }

    private func setState(_ status: ProductState) {
        product.changeState(to: status)
        if status == .archived {
            let total = ((try? modelContext.fetch(FetchDescriptor<Product>())) ?? []).filter { $0.state == .archived }.count
            CelebrationCenter.shared.archived(total: total)
        } else {
            Haptics.soft()
        }
    }

    // MARK: - Плитки: аура срока + две белые

    private var tiles: some View {
        HStack(spacing: 12) {
            expiryTile
            VStack(spacing: 12) {
                openedTile
                ratingTile
            }
            .frame(width: 140)
        }
        .frame(height: 144)
    }

    private func whiteTile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
    }

    private func tileLabel(_ text: String) -> some View {
        Text(text).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted).lineLimit(1).minimumScaleFactor(0.8)
    }

    private func tileValue(_ text: String, color: Color = .bloomInk) -> some View {
        Text(text).font(.app(size: 17, weight: .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
    }

    private var openedTile: some View {
        whiteTile {
            if let opened = product.openingDate {
                let calendar = Calendar.current
                let days = max(calendar.dateComponents([.day], from: calendar.startOfDay(for: opened),
                                                       to: calendar.startOfDay(for: .now)).day ?? 0, 0)
                tileValue(days == 0 ? "Сегодня" : "\(days) \(BloomFormat.days(days))")
                tileLabel("Открыта")
            } else {
                tileValue("Нет")
                tileLabel("Не вскрыта")
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var expiryTile: some View {
        let days = product.daysUntilExpiry
        return ShaderTile(shader: .compact, radius: 30, padding: 0, neon: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(days.map { $0 < 0 } == true ? "Срок вышел" : "До конца срока")
                        .font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomAuraText)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    if let days, days >= 0, days <= 7 { ExpiryChip(tone: .soon, text: "Срочно") }
                }
                .frame(height: 24)
                Spacer(minLength: 4)
                if let days, days >= 0 {
                    HStack(alignment: .bottom, spacing: 8) {
                        if days == 0 {
                            Text("Сегодня").font(.app(size: 22, weight: .semibold))
                        } else {
                            DotNumber(text: "\(days)", size: days > 999 ? 26 : (days > 99 ? 34 : 46))
                            Text(BloomFormat.days(days)).font(.app(size: 15, weight: .semibold))
                                .padding(.bottom, -3)
                        }
                    }
                } else if let date = product.effectiveExpiry {
                    ExpiryChip(tone: .expired, text: BloomFormat.dayMonth(date))
                } else {
                    Text("Не указан").font(.app(size: 17, weight: .semibold))
                }
                Spacer(minLength: 4)
                TickRuler(mark: days.map { 1 - min(max(Double($0), 0) / 30, 1) } ?? 0, gap: 3.5)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(expiryAccessibility)
    }

    private var expiryAccessibility: String {
        guard let days = product.daysUntilExpiry else { return "Срок не указан" }
        if days < 0 { return "Срок вышел" }
        if days == 0 { return "Срок истекает сегодня" }
        return "До конца срока \(days) \(BloomFormat.days(days))"
    }

    private var ratingTile: some View {
        Menu {
            ForEach((1...5).reversed(), id: \.self) { value in
                Button {
                    product.rating = value
                    Haptics.soft()
                } label: {
                    Text(String(repeating: "★", count: value))
                }
            }
            if product.rating > 0 {
                Button("Сбросить оценку", role: .destructive) { product.rating = 0 }
            }
        } label: {
            whiteTile {
                HStack(spacing: 5) {
                    tileValue(product.rating > 0 ? "\(product.rating),0" : "—")
                    Image(systemName: "star.fill").font(.system(size: 14)).foregroundStyle(Color(hex: 0xE0A100))
                }
                tileLabel("Оценка")
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Оценка")
        .accessibilityValue(product.rating > 0 ? "\(product.rating) из 5" : "нет")
    }

    // MARK: - Основная карточка

    private var mainCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Тестирую").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                Toggle("Тестирую", isOn: testingBinding)
                    .toggleStyle(InkToggleStyle())
            }
            .frame(minHeight: 54)
            divider

            HStack(spacing: 12) {
                Text("Где лежит").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .fixedSize()
                TextField("", text: $product.storageLocation,
                          prompt: Text("ванная · полка").foregroundStyle(Color.bloomMuted))
                    .font(.app(size: 15))
                    .foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .location)
                    .submitLabel(.done)
                    .accessibilityLabel("Где лежит")
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 54)
            .contentShape(Rectangle())
            .onTapGesture { focusedField = .location }
            divider

            NavigationLink(destination: NotificationsView()) {
                HStack(spacing: 12) {
                    Text("Напоминание").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer(minLength: 8)
                    Text(reminderValue).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                }
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    /// Заметка, дорожная косметичка, последнее использование.
    private var extraCard: some View {
        VStack(spacing: 0) {
            if let lastUsedText {
                HStack {
                    Text(lastUsedText).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer()
                }
                .frame(minHeight: 54)
                divider
            }

            HStack(alignment: .top, spacing: 12) {
                TextField("", text: $product.reviewText,
                          prompt: Text("Добавить заметку").foregroundStyle(Color.bloomInk), axis: .vertical)
                    .lineLimit(1...8)
                    .font(.app(size: 15, weight: product.reviewText.isEmpty ? .semibold : .regular))
                    .foregroundStyle(Color.bloomInk)
                    .focused($focusedField, equals: .note)
                    .accessibilityLabel("Заметка")
                if product.reviewText.isEmpty {
                    Image(systemName: "plus").font(.system(size: 15, weight: .medium)).foregroundStyle(Color.bloomChevron)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 17)
            .contentShape(Rectangle())
            .onTapGesture { focusedField = .note }
            divider

            HStack(spacing: 12) {
                Text("В дорожной косметичке").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                Toggle("В дорожной косметичке", isOn: $product.isTravel)
                    .toggleStyle(InkToggleStyle())
            }
            .frame(minHeight: 54)
        }
        .padding(.horizontal, 18)
        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private var divider: some View { Rectangle().fill(Color.bloomLine).frame(height: 1) }

    private func rowIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(Color.bloomInk.opacity(0.75))
            .frame(width: 24)
            .accessibilityHidden(true)
    }

    private func infoRow(icon: String, title: String, trailing: String?, chevron: Bool = false) -> some View {
        HStack(spacing: 12) {
            rowIcon(icon)
            Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
            }
            if chevron {
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private var testingBinding: Binding<Bool> {
        Binding(
            get: { product.state == .testing || product.state == .inUse },
            set: { on in
                product.changeState(to: on ? .testing : .open)
                Haptics.soft()
            }
        )
    }

    private var lastUsedText: String? {
        guard let date = product.lastUsedAt else { return nil }
        if Calendar.current.isDateInToday(date) { return "Использовала сегодня" }
        if Calendar.current.isDateInYesterday(date) { return "Использовала вчера" }
        return "Использовала \(BloomFormat.dayMonth(date))"
    }

    private var reminderDate: Date? {
        guard let expiry = product.effectiveExpiry, let days = product.daysUntilExpiry, days >= 0 else { return nil }
        let date = Calendar.current.date(byAdding: .day, value: -7, to: expiry) ?? expiry
        return max(date, Calendar.current.startOfDay(for: .now))
    }

    private var reminderValue: String {
        guard let reminderDate else { return "Нет" }
        return Calendar.current.isDateInToday(reminderDate) ? "Сегодня" : BloomFormat.dayMonthShort(reminderDate)
    }

    private var reminderTitle: String {
        if let reminderDate {
            return Calendar.current.isDateInToday(reminderDate) ? "Напомню сегодня" : "Напомню \(BloomFormat.dayMonth(reminderDate))"
        }
        return "Напоминания"
    }

    // MARK: - Сроки и даты (функции старого экрана)

    private var datesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Сроки и даты").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                ProTag()
                Spacer()
            }
            OptionalDatePicker(title: "Дата покупки / получения", date: $product.purchaseDate)
            OptionalDatePicker(title: "Дата вскрытия", date: $product.openingDate)
            OptionalDatePicker(title: "Срок годности", date: $product.expiryDate)
            AppStepper(
                title: "После вскрытия: \(product.paoMonths > 0 ? "\(product.paoMonths) мес." : "не указано")",
                value: $product.paoMonths,
                range: 0...60
            )
            if let paoDate = product.paoExpiryDate {
                LabeledContent("Годно после вскрытия до", value: paoDate.ruLong)
            }
        }
        .font(.app(size: 15))
        .foregroundStyle(Color.bloomInk)
        .tint(Color.bloomInk)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomCard(radius: 24, padding: 16)
    }

    // MARK: - Отметки и свои значки

    private var activeCustomBadges: [CustomBadge] {
        customBadges.filter { product.customBadgeIDs.contains($0.id) }
    }

    private var marksCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Отметки").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
            FlowChips(spacing: 8) {
                if product.isNew { BloomChip(title: "Новое", isOn: true) }
                BloomChip(title: "Подарок от бренда", isOn: product.isBrandGift) { product.isBrandGift.toggle(); Haptics.soft() }
                BloomChip(title: "Сделать обзор", isOn: product.needsReview) { product.needsReview.toggle(); Haptics.soft() }
                BloomChip(title: "Не понравилось", isOn: product.isDisliked) { product.isDisliked.toggle(); Haptics.soft() }
                ForEach(activeCustomBadges) { badge in
                    BloomChip(title: badge.title, isOn: true) {
                        product.customBadgeIDs.removeAll { $0 == badge.id }
                    }
                    .accessibilityHint("Снять значок")
                }
            }
            NavigationLink(destination: CustomBadgesView(product: product)) {
                BloomRow(icon: "tag", tint: .violet, title: "Свои значки", subtitle: nil) {
                    ProTag()
                }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomCard(radius: 24, padding: 16)
    }

    @ViewBuilder private var metricsCard: some View {
        if product.category != .other {
            VStack(alignment: .leading) {
                ProductMetricsView(product: product)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bloomCard(radius: 24, padding: 16)
        }
    }

    // MARK: - Нижняя кнопка

    private var usedTodayButton: some View {
        Button {
            product.lastUsedAt = .now
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            Label(product.usedToday ? "Отмечено сегодня" : "Использовала сегодня", systemImage: "checkmark")
        }
        .buttonStyle(BloomPrimaryButtonStyle())
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.bloomCanvas.opacity(0), Color.bloomCanvas], startPoint: .top, endPoint: .center)
        )
        .accessibilityHint(product.usedToday ? "Уже отмечено сегодня" : "Отметить, что средство использовано сегодня")
    }

    // MARK: - Действия

    private func duplicate() {
        let copy = product.duplicate()
        modelContext.insert(copy)
        for rating in copy.metricRatings ?? [] {
            modelContext.insert(rating)
        }
        try? modelContext.save()
        showsDuplicateConfirmation = true
    }

    private func renderShareImage() {
        shareImage = ShareCardView.render(
            title: product.displayName,
            subtitle: product.brand.isEmpty ? categoryTitle : product.brand,
            products: [product]
        )
    }

    /// Свайп от левого края назад (системная панель скрыта).
    private var edgeSwipeBack: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                if value.startLocation.x < 28, value.translation.width > 90,
                   abs(value.translation.height) < 80 {
                    dismiss()
                }
            }
    }
}

// MARK: - Чёрный переключатель

private struct InkToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { configuration.isOn.toggle() }
        } label: {
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(configuration.isOn ? Color.bloomInk : Color(hex: 0xE3E2E8))
                    .frame(width: 50, height: 30)
                Circle()
                    .fill(Color.white)
                    .frame(width: 24, height: 24)
                    .padding(3)
            }
            .frame(width: 50, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

// MARK: - Перенос чипов по строкам

private struct FlowChips: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
