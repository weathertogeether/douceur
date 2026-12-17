import SwiftUI
import SwiftData
import PhotosUI

/// Карточка средства (макет 04-Card2).
struct ProductDetailView: View {
    @Query private var customCategories: [CustomCategory]
    @Query private var customBadges: [CustomBadge]
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showsDeleteConfirmation = false
    @State private var shareImage: Image?
    @State private var showsShadePicker = false
    @State private var showsPhotoLibrary = false
    @State private var showsCamera = false
    @State private var photoItem: PhotosPickerItem?
    @State private var scrollToMetrics = 0
    @State private var showsReminders = false
    @State private var scrollToDates = 0
    @State private var editingDate: DateField?
    @State private var showsBuyAgain = false
    @State private var showsFinishedPrompt = false
    @State private var showsLimit = false
    @State private var showsSpareConfirmation = false
    @State private var showsPacks = false
    @State private var showsEdit = false
    @State private var badgeInfo: BadgeKind?
    @State private var priceText = ""
    @State private var volumeText = ""
    @AppStorage(CardColorMode.storageKey) private var colorMode = CardColorMode.standard.rawValue
    @FocusState private var focusedField: Field?

    private enum Field { case location, note, volume, price, shop }
    private enum DateField: Hashable { case purchase, opening, expiry }

    /// Всё, от чего зависит напоминание: при изменении перепланируем.
    private var reminderSignature: String {
        [product.expiryDate?.description ?? "-", product.openingDate?.description ?? "-", "\(product.paoMonths)",
         product.state.rawValue, "\(product.reminderEnabled)", "\(product.reminderLeadDays)", "\(product.reminderHour)"]
            .joined(separator: "|")
    }

    var body: some View {
        mainBody
            .alert("Ещё одна такая — на полке", isPresented: $showsSpareConfirmation) {
                Button("Готово") {}
            } message: {
                Text("Закрытая карточка с тем же названием, оттенком и оценками. Даты — свои.")
            }
            .alert("Закончилось?", isPresented: $showsFinishedPrompt) {
                Button("Да, закончилось") { finish() }
                Button("Ещё есть", role: .cancel) { product.remainingPercent = 5 }
            } message: {
                Text("Перенесём в «Обновить» — купить снова можно одним нажатием.")
            }
            .sheet(isPresented: $showsBuyAgain) { BuyAgainSheet(product: product) }
            .sheet(isPresented: $showsEdit) { EditProductSheet(product: product) }
            .sheet(isPresented: $showsLimit) { ProLimitSheet(typeTitle: categoryTitle) }
    }

    private var mainBody: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    header
                    photo.padding(.top, -14)
                    titleBlock.padding(.top, 8)
                    statusSegmented
                    if !product.isOnShelf { lifecycleCard }
                    // Закончившемуся средству сроки, «Тестирую» и напоминание уже не нужны.
                    if product.isOnShelf {
                        tiles
                        if product.isOpened { remainingCard }
                        mainCard
                    }
                    metricsCard.id("metrics")
                    extraCard
                    datesCard.id("dates")
                    purchaseCard
                    if showsPackHistory { packsCard }
                    marksCard
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
            .onChange(of: scrollToMetrics) { _, _ in
                withAnimation(.snappy) { proxy.scrollTo("metrics", anchor: .top) }
            }
            .onChange(of: scrollToDates) { _, _ in
                withAnimation(.snappy) { proxy.scrollTo("dates", anchor: .top) }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(cardBackground)
        .overlay(alignment: .top) { StatusBarScrim() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if product.isOnShelf { usedTodayButton }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .hidesBloomTabBar()
        .simultaneousGesture(edgeSwipeBack)
        .onAppear {
            renderShareImage()
            // Старые фото без посчитанных цветов — считаем один раз.
            if product.photoData != nil, product.photoPaletteHex.isEmpty { product.refreshPhotoPalette() }
            priceText = product.price.map { $0.formatted(.number.grouping(.never).precision(.fractionLength(0...2))) } ?? ""
            volumeText = product.volumeValue.map { $0.formatted(.number.grouping(.never).precision(.fractionLength(0...1))) } ?? ""
            if ProcessInfo.processInfo.arguments.contains("-open-buy-again"), !product.isOnShelf { showsBuyAgain = true }
            if ProcessInfo.processInfo.arguments.contains("-card-open-packs") { showsPacks = true }
            if ProcessInfo.processInfo.arguments.contains("-open-badge-gift") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { badgeInfo = .gift }
            }
            if ProcessInfo.processInfo.arguments.contains("-card-scroll-purchase") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { scrollToDates += 1 }
            }
        }
        // Дата вскрытия меняет только «Закрыто ↔ Открыто»: архив, «Подарить», «Тестирую»
        // и «Постоянный уход» без спроса не трогаем (BUG-11).
        .onChange(of: product.openingDate) { _, date in
            if date != nil {
                if product.state == .closed || product.state == .purchased { product.state = .open }
            } else if product.state == .open {
                product.state = .closed
            }
        }
        .photosPicker(isPresented: $showsPhotoLibrary, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let prepared = ProductPhoto.prepared(data) {
                    product.photoData = prepared
                    product.refreshPhotoPalette()
                    renderShareImage()
                }
                photoItem = nil
            }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { image in
                if let prepared = ProductPhoto.prepared(image) {
                    product.photoData = prepared
                    product.refreshPhotoPalette()
                    renderShareImage()
                }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showsReminders) { ProductReminderSheet(product: product) }
        .onChange(of: reminderSignature) { _, _ in
            ExpiryReminders.shared.scheduleSoon(context: modelContext)
        }
        .sheet(isPresented: $showsShadePicker) {
            ShadePickerSheet(shade: $product.shade, shadeHex: $product.shadeHex)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-open-shade"), isMakeup { showsShadePicker = true }
            if ProcessInfo.processInfo.arguments.contains("-open-reminder") { showsReminders = true }
            if ProcessInfo.processInfo.arguments.contains("-card-edit-expiry") { editingDate = .expiry }
            if ProcessInfo.processInfo.arguments.contains("-card-scroll-dates") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { scrollToDates += 1 }
            }
            if ProcessInfo.processInfo.arguments.contains("-card-scroll-metrics") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { scrollToMetrics += 1 }
            }
        }
        .alert("Удалить средство?", isPresented: $showsDeleteConfirmation) {
            Button("Удалить", role: .destructive) {
                modelContext.delete(product)
                ExpiryReminders.shared.scheduleSoon(context: modelContext)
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
                               color: product.isFavorite ? Color.heartOn : .bloomInk)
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
                showsEdit = true
            } label: {
                Label("Изменить", systemImage: "pencil")
            }
            Button {
                addSpare()
            } label: {
                Label("Ещё одна такая", systemImage: "plus.square.on.square")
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

    /// Фото на белой плитке; за ней — медленно переливающаяся аура (только здесь, не в списках).
    /// Нажатие на фото: выбрать из галереи, снять камерой, удалить.
    private var photo: some View {
        Menu {
            Button {
                showsPhotoLibrary = true
            } label: {
                Label(product.photoData == nil ? "Выбрать из галереи" : "Заменить из галереи", systemImage: "photo.on.rectangle")
            }
            if ProductPhoto.isCameraAvailable {
                Button {
                    showsCamera = true
                } label: {
                    Label("Сфотографировать", systemImage: "camera")
                }
            }
            if product.photoData != nil {
                Divider()
                Button(role: .destructive) {
                    product.photoData = nil
                    product.refreshPhotoPalette()
                    renderShareImage()
                } label: {
                    Label("Удалить фото", systemImage: "trash")
                }
            }
        } label: {
            ProductThumb(product: product, size: CGSize(width: 130, height: 140), radius: 32, showsBackdrop: false)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                .background {
                    PhotoHalo(size: CGSize(width: 130, height: 140), frozenPhase: Self.debugHaloPhase,
                              palette: usesProductColor ? product.haloPalette : nil)
                }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: product.photoData == nil ? "camera.fill" : "pencil")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(Color.bloomInk, in: Circle())
                        .overlay(Circle().stroke(Color.white, lineWidth: 2))
                        .offset(x: 6, y: 6)
                }
                .contentShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .accessibilityLabel(product.photoData == nil ? "Добавить фото" : "Изменить фото")
        .frame(maxWidth: .infinity)
    }

    /// Только для снимков: `-halo-phase 0.3` замораживает ауру на моменте цикла.
    private static var debugHaloPhase: Double? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-halo-phase"), i + 1 < args.count else { return nil }
        return Double(args[i + 1])
    }

    private var titleBlock: some View {
        VStack(spacing: 2) {
            Text(product.displayName)
                .font(.app(size: 28, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(([product.brand, categoryTitle.lowercased()] + (product.quantity > 1 ? ["\(product.quantity) шт."] : [])
                   + [product.volumeText].compactMap { $0 })
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.app(size: 15))
                .foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
            if let line = product.priceShopLine {
                Text(line)
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomChevron)
                    .lineLimit(1)
                    .padding(.top, 2)
                    .accessibilityLabel("Цена и магазин: \(line)")
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Средство из косметички: встроенный тип макияжа или своя подкатегория в разделе макияжа.
    private var isMakeup: Bool {
        if let custom = customCategories.first(where: { $0.id == product.customCategoryID }) {
            return custom.sectionKey.hasPrefix(BeautyGroup.makeup.rawValue)
        }
        return product.supportsShade
    }

    private var categoryTitle: String {
        customCategories.first { $0.id == product.customCategoryID }?.title
            ?? (product.hasCategory ? product.category.title : "Средство")
    }

    // MARK: - Статус

    private enum Phase: Hashable { case new, open, finished }

    private var currentPhase: Phase {
        switch product.state {
        case .archived, .finished, .gone, .refill: .finished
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
                case .finished: finish()
                }
            }
        )
    }

    private var statusSegmented: some View {
        BloomSegmented(options: [(Phase.new, "Новое"), (.open, "Открыто"), (.finished, "Закончилось")],
                       selection: phase)
    }

    private func setState(_ status: ProductState) {
        if status == .refill { finish(); return }
        if status.isArchived { product.markDiscarded(); Haptics.soft(); return }
        // Из «Обновить»/архива обратно на полку без «Купила снова» — просто снимаем отметку окончания.
        if !product.isOnShelf { product.finishedAt = nil }
        product.changeState(to: status)
        Haptics.soft()
    }

    /// «Закончилось» → «Обновить».
    private func finish() {
        withAnimation(.snappy) { product.finishWithUndo() }
        try? modelContext.save()
        let total = ((try? modelContext.fetch(FetchDescriptor<Product>())) ?? []).filter { !$0.isOnShelf }.count
        CelebrationCenter.shared.archived(total: total)
    }

    // MARK: - Закончилось: купить снова или выбросить

    private var lifecycleCard: some View {
        let refill = product.state == .refill
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(refill ? "Купить снова?" : "В архиве")
                    .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text(lifecycleSubtitle).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button { showsBuyAgain = true } label: {
                    Text("Купила снова").font(.app(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.bloomInk, in: Capsule())
                }
                .buttonStyle(.plain)
                if refill {
                    Button {
                        withAnimation(.snappy) { product.discardWithUndo() }
                        try? modelContext.save()
                        Haptics.soft()
                    } label: {
                        Text("Выбросила").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.bloomCanvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomCard(radius: 24, padding: 16)
    }

    private var lifecycleSubtitle: String {
        var parts: [String] = []
        if let finished = product.finishedAt { parts.append("Закончилось \(BloomFormat.dayMonth(finished))") }
        if product.state == .refill {
            if let left = product.daysUntilAutoArchive {
                parts.append(left == 0 ? "сегодня уйдёт в архив" : "в архив через \(left) \(BloomFormat.days(left))")
            }
        } else {
            parts.append("карточка вернётся на полку с новыми датами")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Сколько осталось

    private var remainingCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Сколько осталось").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer()
                Text("\(product.remainingPercent)%").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            RemainingSlider(value: $product.remainingPercent) { value in
                if value == 0 { showsFinishedPrompt = true }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    // MARK: - Покупка: источник, объём, цена, магазин

    private var sourceBinding: Binding<Bool> {
        Binding(get: { product.isBrandGift }, set: { gift in
            product.isBrandGift = gift
            product.source = gift ? .brandPR : .bought
        })
    }

    private var purchaseCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text("Откуда").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                SourceSegmented(isGift: sourceBinding)
                    .frame(width: 190)
            }
            .frame(minHeight: 58)
            divider
            HStack(spacing: 10) {
                Text("Объём").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                TextField("", text: $volumeText, prompt: Text("не указан").foregroundStyle(Color.bloomMuted))
                    .keyboardType(.decimalPad)
                    .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .volume)
                    .onChange(of: volumeText) { _, text in product.volumeValue = Self.number(text) }
                    .accessibilityLabel("Объём")
                Menu {
                    Picker("Единица", selection: $product.volumeUnit) {
                        ForEach(VolumeUnit.allCases) { Text($0.rawValue).tag($0.rawValue) }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(product.volumeUnit).font(.app(size: 15, weight: .semibold))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(Color.bloomInk)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(Color.bloomCanvas, in: Capsule())
                }
                .accessibilityLabel("Единица объёма: \(product.volumeUnit)")
            }
            .frame(minHeight: 54)
            divider
            HStack(spacing: 10) {
                Text("Цена").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                TextField("", text: $priceText, prompt: Text("только для вас").foregroundStyle(Color.bloomMuted))
                    .keyboardType(.decimalPad)
                    .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .price)
                    .onChange(of: priceText) { _, text in
                        product.price = Self.number(text)
                        if product.currencyCode.isEmpty { product.currencyCode = Lifecycle.defaultCurrency }
                    }
                    .accessibilityLabel("Цена")
                Text(currencySymbol).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
            }
            .frame(minHeight: 54)
            divider
            HStack(spacing: 12) {
                Text("Магазин").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                TextField("", text: $product.shop, prompt: Text("где купила").foregroundStyle(Color.bloomMuted))
                    .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .shop)
                    .submitLabel(.done)
                    .accessibilityLabel("Магазин")
            }
            .frame(minHeight: 54)
        }
        .padding(.horizontal, 18)
        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if focusedField == .volume || focusedField == .price {
                    Spacer()
                    Button("Готово") { focusedField = nil }
                }
            }
        }
    }

    private var currencySymbol: String {
        let code = Lifecycle.defaultCurrency
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = code; f.locale = Locale(identifier: "ru_RU")
        return f.currencySymbol ?? code
    }

    static func number(_ text: String) -> Double? {
        let clean = text.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: "")
        guard let value = Double(clean), value > 0 else { return nil }
        return value
    }

    // MARK: - История упаковок (Pro)

    private var showsPackHistory: Bool { product.packCount > 1 || !product.packHistory.isEmpty }

    private var packsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { showsPacks.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text("Упаковки").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    if !ProAccess.isPro { ProTag() }
                    Spacer(minLength: 8)
                    Text(packSummary).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.bloomChevron)
                        .rotationEffect(.degrees(showsPacks ? 90 : 0))
                }
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showsPacks {
                if ProAccess.isPro {
                    ForEach(product.packHistory.sorted { $0.number > $1.number }, id: \.number) { pack in
                        divider
                        HStack {
                            Text("\(pack.number)-я").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                .frame(width: 36, alignment: .leading)
                            Text("\(BloomFormat.dayMonthShort(pack.start)) — \(BloomFormat.dayMonthShort(pack.end))")
                                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                            Spacer()
                            Text(pack.discarded ? "выбросила" : "хватило на \(pack.days) \(BloomFormat.days(pack.days))")
                                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        }
                        .frame(minHeight: 44)
                    }
                } else {
                    divider
                    Text("История упаковок и сколько хватило каждой — в Pro")
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .padding(.vertical, 12)
                }
            }
        }
        .padding(.horizontal, 18)
        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private var packSummary: String {
        let current = product.isOnShelf ? "сейчас \(product.packCount)-я" : "было \(product.packCount)"
        let finished = product.packHistory.filter { !$0.discarded }
        guard ProAccess.isPro, !finished.isEmpty else { return current }
        let average = finished.map(\.days).reduce(0, +) / finished.count
        return "\(current) · ~\(average) дн"
    }

    // MARK: - Цвет карточки

    private var usesProductColor: Bool { colorMode == CardColorMode.product.rawValue }

    /// Фон #F2F2F4; в режиме «По средству» сверху — лёгкий оттенок средства, тающий к ~40 % высоты.
    private var cardBackground: some View {
        ZStack {
            Color.bloomCanvas
            if usesProductColor, let accent = product.accentColor {
                // Очень лёгкий оттенок только у самого верха: серый фон #F2F2F4 остаётся серым.
                LinearGradient(stops: [.init(color: accent.opacity(0.09), location: 0),
                                       .init(color: accent.opacity(0.03), location: 0.18),
                                       .init(color: Color.bloomCanvas.opacity(0), location: 0.32)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea()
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

    /// Плитка оценки: значение и пять точек — по точкам можно сразу оценить, остальное ведёт к показателям.
    private var ratingTile: some View {
        whiteTile {
            Button {
                scrollToMetrics += 1
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    tileValue(product.rating > 0 ? "\(product.rating),0" : "—")
                    tileLabel(product.rating > 0 ? "оценка" : "оценить")
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Перейти к оценке и показателям")
            RatingDots(value: product.rating, title: "Общая оценка") { value in
                withAnimation(.snappy) { product.rating = value }
            }
            .frame(height: 26)
        }
    }

    // MARK: - Основная карточка

    private var mainCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Тестирую").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text("Пробую новое средство — отмечу, подошло ли")
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle("Тестирую", isOn: testingBinding)
                    .toggleStyle(InkToggleStyle())
            }
            .padding(.vertical, 8)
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

            if isMakeup {
                ShadeRow(shade: product.shade, shadeHex: product.shadeHex) { showsShadePicker = true }
                divider
            }

            // NotificationsView — самостоятельный экран со своим NavigationStack: открываем листом.
            // Раньше он пушился в стек карточки (стек в стеке) — на устройстве это роняло приложение.
            Button { showsReminders = true } label: {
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
                Text("Беру в поездки").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                Toggle("Беру в поездки", isOn: $product.isTravel)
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
                if on {
                    product.stateBeforeTesting = product.state.rawValue
                    product.changeState(to: .testing)
                } else {
                    // Возвращаем прежний статус («Постоянный уход» не теряется, BUG-10).
                    let previous = ProductState(rawValue: product.stateBeforeTesting)
                    let back: ProductState = (previous?.isActive == true && previous != .testing) ? previous! : .open
                    product.changeState(to: back.impliesOpened || back == .closed ? back : .open)
                    product.stateBeforeTesting = ""
                }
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

    private var reminderValue: String {
        guard product.reminderEnabled else { return "Выкл" }
        guard product.effectiveExpiry != nil else { return "Нет срока" }
        guard let date = ExpiryReminders.fireDate(for: product) else { return "Срок прошёл" }
        return "\(BloomFormat.dayMonthShort(date)), \(String(format: "%02d:00", product.reminderHour))"
    }

    // MARK: - Сроки и даты (функции старого экрана)

    /// Даты бесплатны. Значение справа, как у «Где лежит»; нажатие ставит дату и открывает календарь,
    /// «Убрать дату» — очищает.
    private var datesCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Сроки и даты").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .padding(.top, 16).padding(.bottom, 4)
            dateRow(.purchase, title: "Дата покупки", date: $product.purchaseDate, empty: "Не указана")
            divider
            dateRow(.opening, title: "Дата вскрытия", date: $product.openingDate, empty: "Не вскрыто")
            divider
            dateRow(.expiry, title: "Годен до", date: $product.expiryDate, empty: "Не указан")
            divider
            Menu {
                Picker("После вскрытия", selection: $product.paoMonths) {
                    Text("Не указано").tag(0)
                    ForEach([3, 6, 9, 12, 18, 24, 36], id: \.self) { Text("\($0) мес").tag($0) }
                }
            } label: {
                BloomValueRow(title: "После вскрытия",
                              value: product.paoMonths > 0 ? "\(product.paoMonths) мес" : "Не указано",
                              subtitle: product.paoExpiryDate.map { "годно до \(BloomFormat.dayMonth($0))" })
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private func dateRow(_ field: DateField, title: String, date: Binding<Date?>, empty: String) -> some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy) {
                    if editingDate == field {
                        editingDate = nil
                    } else {
                        if date.wrappedValue == nil { date.wrappedValue = Calendar.current.startOfDay(for: .now) }
                        editingDate = field
                    }
                }
            } label: {
                BloomValueRow(title: title, value: date.wrappedValue.map { $0.ruLong } ?? empty,
                              chevronRotated: editingDate == field)
            }
            .buttonStyle(.plain)
            if editingDate == field {
                HStack {
                    DatePicker("Дата", selection: Binding(get: { date.wrappedValue ?? .now }, set: { date.wrappedValue = $0 }),
                               displayedComponents: .date)
                        .labelsHidden()
                        .tint(Color.bloomInk)
                    Spacer()
                    Button {
                        withAnimation(.snappy) {
                            date.wrappedValue = nil
                            editingDate = nil
                        }
                    } label: {
                        Text("Убрать дату")
                            .font(.app(size: 13, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(Color.bloomCanvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 12)
            }
        }
    }

    // MARK: - Отметки и свои значки

    private var activeCustomBadges: [CustomBadge] {
        customBadges.filter { product.customBadgeIDs.contains($0.id) }
    }

    /// Значки по исходному ТЗ: Новое (само, 7 дней) → Любимое (одним касанием) → Подарок от бренда →
    /// Сделать обзор (пояснение и «Снять значок») → Не вскрыто / Открыто; ниже — свои значки (Pro, до 3).
    /// Мягкие чипы с иконкой, без чёрной заливки: чёрная на карточке только главная кнопка.
    private var marksCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Значки").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
            FlowChips(spacing: 8) {
                if product.isNew {
                    BadgeChip(title: "Новое", icon: "star.fill", tint: .mint, isOn: true) { badgeInfo = .new }
                }
                BadgeChip(title: "Любимое", icon: product.isFavorite ? "heart.fill" : "heart", tint: .pink,
                          isOn: product.isFavorite) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { product.isFavorite.toggle() }
                    Haptics.soft()
                }
                BadgeChip(title: "Подарок от бренда", icon: product.isBrandGift ? "gift.fill" : "gift", tint: .violet,
                          isOn: product.isBrandGift) { badgeInfo = .gift }
                BadgeChip(title: "Сделать обзор", icon: product.needsReview ? "video.fill" : "video", tint: .blue,
                          isOn: product.needsReview) { badgeInfo = .review }
                BadgeChip(title: product.isOpened ? "Открыто" : "Не вскрыто",
                          icon: product.isOpened ? "seal.fill" : "seal", tint: .peach,
                          isOn: product.isOpened) { badgeInfo = .opened }
                ForEach(activeCustomBadges) { badge in
                    BadgeChip(title: badge.title, icon: badge.systemImage, tint: .lavender, isOn: true) {
                        product.customBadgeIDs.removeAll { $0 == badge.id }
                    }
                    .accessibilityHint("Снять значок")
                }
            }
            NavigationLink(destination: CustomBadgesView(product: product)) {
                BloomRow(icon: "tag", tint: .violet, title: "Свои значки", subtitle: "до 3") {
                    if !ProAccess.isPro { ProTag() }
                }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomCard(radius: 24, padding: 16)
        .sheet(item: $badgeInfo) { kind in
            BadgeInfoSheet(kind: kind, product: product)
        }
    }

    private var metricsCard: some View {
        ProductMetricsView(product: product)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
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

    /// «Ещё одна такая»: закрытая копия с теми же данными, кроме дат (без Pro — с учётом лимита типа).
    private func addSpare() {
        guard Lifecycle.canAdd(key: product.limitKey, context: modelContext) else {
            showsLimit = true
            return
        }
        let copy = product.spareCopy()
        modelContext.insert(copy)
        for rating in copy.metricRatings ?? [] {
            modelContext.insert(rating)
        }
        try? modelContext.save()
        showsSpareConfirmation = true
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
