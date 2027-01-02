import SwiftUI
import SwiftData
import StoreKit
import PhotosUI
import UserNotifications

/// Ссылки поддержки. Пока не заданы — строки всё равно видны, а по нажатию рядом появляется «Скоро».
enum ProfileLinks {
    /// Адрес для писем с отзывами, например "hello@example.com". Заполнить перед релизом.
    static let feedbackEmail: String? = "douceur.app.support@gmail.com"
    /// Apple ID приложения из App Store Connect (только цифры). Нужен для «Оценить в App Store».
    static let appStoreID: String? = nil
    static let privacyPolicy: URL? = ProLinks.privacy
    static let terms: URL? = ProLinks.terms
    static let support: URL? = nil
}

/// Профиль: имя, Pro, настройки и поддержка. Открывается с аватара на Главной.
struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.colorScheme) private var scheme
    @AppStorage("profile-name") private var name = ""
    @AppStorage(Lifecycle.refillDaysKey) private var refillDays = Lifecycle.defaultRefillDays
    @AppStorage(Lifecycle.currencyKey) private var currency = ""
    @AppStorage(AppAppearance.key) private var appearance = AppAppearance.system.rawValue
    @Query private var products: [Product]

    @State private var showPro = false
    @State private var showManageSubscription = false
    private var store: ProStore { .shared }
    private var access: ProAccessState { .shared }
    @State private var showNotifications = false
    @State private var showBackup = ProcessInfo.processInfo.arguments.contains("-open-backup")
    /// Состояние системного разрешения на уведомления: для подписи у строки «Напоминания».
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    /// Подпись под строкой «Проверить напоминание» после нажатия.
    @State private var reminderTestNote: String?
    @State private var showOnboarding = false
    /// Строка, рядом с которой сейчас показано «Скоро».
    @State private var soonRow: String?
    @FocusState private var nameFocused: Bool
    @ObservedObject private var avatarStore = ProfilePhotoStore.shared
    @State private var showsAvatarLibrary = false
    @State private var showsAvatarCamera = false
    /// Фото, выбранное для аватара: сначала кадрирование, потом сохранение.
    @State private var cropSource: AvatarCropSource?
    @State private var avatarItem: PhotosPickerItem?

    /// r24: Профиль — вкладка панели: без «Назад», панель видна.
    var isTab = false

    private var activeCount: Int { products.filter(\.isOnShelf).count }
    /// «Допользовала» — только закончившиеся упаковки, без выброшенного (NEW-15).
    private var finishedCount: Int { Lifecycle.usedUpTotal(products) }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !isTab {
                    HStack {
                        RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismiss() }
                        Spacer()
                    }
                    .padding(.top, 8)
                }

                BloomTitle(title: L("Профиль")).padding(.top, isTab ? 8 : 16)

                header.padding(.top, 20)
                proTile.padding(.top, 16)

                sectionTitle(L("Разделы"))
                VStack(spacing: 0) {
                    NavigationLink { BrandsDirectoryView(embedded: true) } label: {
                        BloomRow(icon: "rosette", tint: .aqua, title: L("Мои бренды"), subtitle: myBrandsSubtitle) { EmptyView() }
                    }
                    .buttonStyle(.plain)
                    divider
                    NavigationLink { StatsView() } label: {
                        BloomRow(icon: "chart.bar", tint: .aqua, title: L("Статистика"), subtitle: L("Траты, пустые баночки, серия дней")) { EmptyView() }
                    }
                    .buttonStyle(.plain)
                    divider
                    NavigationLink { CalendarView() } label: {
                        BloomRow(icon: "calendar", tint: .aqua, title: L("Календарь"), subtitle: L("Заметки и использование")) { EmptyView() }
                    }
                    .buttonStyle(.plain)
                }
                .bloomCard(radius: 24, padding: 16)

                // 20.12: все настройки в одном месте — напоминания, оформление, валюта, «Пора обновить».
                sectionTitle(L("Настройки"))
                VStack(spacing: 0) {
                    rowButton("bell", .gold, L("Напоминания"), remindersSubtitle) { showNotifications = true }
                    divider
                    rowButton("icloud", .gold, L("Копия в iCloud"), backupSubtitle) { showBackup = true }
                    divider
                    Menu {
                        Picker(L("Оформление"), selection: $appearance) {
                            ForEach(AppAppearance.allCases) { Text($0.title).tag($0.rawValue) }
                        }
                    } label: {
                        BloomRow(icon: "circle.lefthalf.filled", tint: .gold, title: L("Оформление"),
                                 subtitle: (AppAppearance(rawValue: appearance) ?? .system).title) { EmptyView() }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-appearance")
                    divider
                    Menu {
                        Picker(L("Валюта по умолчанию"), selection: $currency) {
                            Text(L("Как в телефоне")).tag("")
                            ForEach(Lifecycle.currencyOptions, id: \.code) { Text($0.title).tag($0.code) }
                        }
                    } label: {
                        BloomRow(icon: "banknote", tint: .gold, title: L("Валюта по умолчанию"), subtitle: currencySubtitle) { EmptyView() }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-currency")
                    divider
                    Menu {
                        Picker(L("Держать в «Пора обновить»"), selection: $refillDays) {
                            ForEach(Lifecycle.refillOptions, id: \.self) { Text(Lifecycle.refillTitle($0)).tag($0) }
                        }
                    } label: {
                        BloomRow(icon: "arrow.triangle.2.circlepath", tint: .gold, title: L("«Пора обновить»"),
                                 subtitle: refillSubtitle) {
                            if !ProAccess.isPro { ProTag() }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(!ProAccess.isPro)
                    divider
                    rowButton("sparkles", .gold, L("Экраны знакомства"), L("Показать снова")) { showOnboarding = true }
                    if showsTesterRow {
                        divider
                        testerRow
                        divider
                        reminderTestRow
                    }
                }
                .bloomCard(radius: 24, padding: 16)
                .onChange(of: appearance) { _, value in
                    AppAppearance.apply(AppAppearance(rawValue: value) ?? .system)
                    WidgetBridge.themeChanged()
                }

                sectionTitle(L("Поддержка"))
                VStack(spacing: 0) {
                    rowButton("star", .aqua, L("Оценить Douceur"), L("Это нам очень поможет")) { rate() }
                    divider
                    linkRow("envelope", .aqua, L("Написать нам"), L("Идеи, ошибки, пожелания"),
                            url: ProfileLinks.feedbackEmail.flatMap(mailURL))
                    divider
                    if access.plan?.isSubscription == true {
                        rowButton("creditcard", .aqua, L("Управлять подпиской"), L("Сменить план или отменить")) {
                            showManageSubscription = true
                        }
                        divider
                    }
                    Button { restorePurchases() } label: {
                        BloomRow(icon: "arrow.clockwise", tint: .aqua, title: L("Восстановить покупки"),
                                 subtitle: L("Если Pro уже был куплен")) {
                            if store.isRestoring { ProgressView().controlSize(.small) }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isBusy)
                    divider
                    linkRow("lock", .aqua, L("Политика конфиденциальности"), nil, url: ProfileLinks.privacyPolicy)
                    divider
                    linkRow("doc.text", .aqua, L("Условия использования"), nil, url: ProfileLinks.terms)
                }
                .bloomCard(radius: 24, padding: 16)

                Text(versionText)
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
                    .id("version")
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 120)
        }
        .onAppear {
            // Только для проверки в симуляторе: `-profile-bottom` прокручивает к концу.
            if ProcessInfo.processInfo.arguments.contains("-profile-bottom") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo("version", anchor: .center) }
            }
        }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        // Ревью r10: в профиле не подсвечиваем вкладку «Главная» — нижней панели здесь нет.
        // r24: во вкладке панель на месте.
        .modifier(R24HidesTabBar(enabled: !isTab))
        .keyboardDoneBar()
        .sheet(isPresented: $showPro) { ProInfoView() }
        .manageSubscriptionsSheet(isPresented: $showManageSubscription)
        .photosPicker(isPresented: $showsAvatarLibrary, selection: $avatarItem, matching: .images)
        .onChange(of: avatarItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    cropSource = AvatarCropSource(image: image)
                }
                avatarItem = nil
            }
        }
        .fullScreenCover(isPresented: $showsAvatarCamera) {
            CameraPicker { image in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { cropSource = AvatarCropSource(image: image) }
            }.ignoresSafeArea()
        }
        .fullScreenCover(item: $cropSource) { source in
            AvatarCropView(image: source.image) { avatarStore.set($0) }
        }
        .onAppear {
            // Только для снимков: `-avatar-crop` — экран кадрирования с картинкой из каталога.
            if ProcessInfo.processInfo.arguments.contains("-avatar-crop"), let demo = UIImage(named: "LaunchOrb") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { cropSource = AvatarCropSource(image: demo) }
            }
        }
        .sheet(isPresented: $showNotifications, onDismiss: refreshNotificationStatus) { NotificationsView() }
        .sheet(isPresented: $showBackup) { BackupView() }
        .task { notificationStatus = await ExpiryReminders.shared.authorizationStatus() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            refreshNotificationStatus()
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView { showOnboarding = false }
                // Знакомство всегда светлое (решение 30.12).
                .environment(\.colorScheme, .light)
                .preferredColorScheme(.light)
        }
    }

    private var currencySubtitle: String {
        if currency.isEmpty { return L("Как в телефоне · \(Lifecycle.defaultCurrency)") }
        return Lifecycle.currencyOptions.first { $0.code == currency }?.title ?? currency
    }

    private var refillSubtitle: String {
        guard ProAccess.isPro else { return L("Месяц, потом в архив") }
        return refillDays == 0 ? L("Не убирать в архив") : L("\(Lifecycle.refillTitle(refillDays)), потом в архив")
    }

    // MARK: Шапка

    private var header: some View {
        HStack(spacing: 14) {
            // Нажатие на аватар: выбрать фото, снять камерой или убрать.
            Menu {
                Button { showsAvatarLibrary = true } label: { Label(L("Выбрать из фото"), systemImage: "photo.on.rectangle") }
                if ProductPhoto.isCameraAvailable {
                    Button { showsAvatarCamera = true } label: { Label(L("Сделать фото"), systemImage: "camera") }
                }
                if avatarStore.image != nil {
                    Button(role: .destructive) { avatarStore.remove() } label: { Label(L("Убрать фото"), systemImage: "trash") }
                }
            } label: {
                ProfileAvatar(name: name, size: 64, fill: BloomTint.lavender.soft)
                    .environment(\.colorScheme, .light) // тёмная буква на пастели и в тёмной теме
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color.bloomOnInk)
                            .frame(width: 22, height: 22)
                            .background(Color.bloomInk, in: Circle())
                            .overlay(Circle().stroke(Color.bloomCard, lineWidth: 2))
                            .offset(x: 2, y: 2)
                    }
            }
            .accessibilityLabel(L("Фото профиля"))
            .accessibilityHint(L("Выбрать, снять или убрать"))
            VStack(alignment: .leading, spacing: 4) {
                TextField("", text: $name, prompt: Text(L("Ваше имя")).foregroundStyle(Color.bloomChevron))
                    .font(.app(size: 22, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onSubmit { nameFocused = false }
                    .focused($nameFocused)
                    .accessibilityLabel(L("Имя"))
                Text(L("\(activeCount) на полке · закончилось \(finishedCount)"))
                    .font(.app(size: 14))
                    .foregroundStyle(Color.bloomMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
            if !nameFocused {
                Image(systemName: "pencil")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.bloomChevron)
                    .accessibilityHidden(true)
            }
        }
        .bloomCard(radius: 24, padding: 16)
        .contentShape(Rectangle())
        .onTapGesture { nameFocused = true }
    }

    // MARK: Pro

    private static let isUITesting = ProcessInfo.processInfo.arguments.contains("-ui-testing")

    /// Метка справа от «Douceur Pro»: купленный план или тестовый режим. Без Pro метки нет.
    private var proStatus: String? {
        if ProAccess.forcedFree { return nil }
        if let plan = access.plan { return plan.title }
        // На снимках и в UI-тестах экран выглядит как в App Store: без тестовых пометок.
        if access.isTestBuild, access.testerOn, !Self.isUITesting { return L("Тестовый режим") }
        return nil
    }

    /// Строка под заголовком, когда Pro куплен: какой план и до какого дня.
    private var proPlanLine: String? {
        guard !ProAccess.forcedFree, let plan = access.plan else { return nil }
        if plan == .lifetime { return L("Pro с вами навсегда") }
        guard let expiry = access.expiry else { return L("Подписка активна") }
        return L("Подписка активна до \(BloomFormat.dayMonthYear(expiry))")
    }

    private var proButtonTitle: String {
        access.plan != nil && !ProAccess.forcedFree ? L("Что входит в Pro") : L("Подробнее о Pro")
    }

    /// Строка «Тестовый режим Pro» есть только в тестовых сборках (отладка, симулятор, TestFlight).
    private var showsTesterRow: Bool { access.isTestBuild && !Self.isUITesting }

    private var testerRow: some View {
        Toggle(isOn: Binding(get: { access.testerOn }, set: { access.setTester($0) })) {
            HStack(spacing: 12) {
                SoftIcon(systemName: "flask", tint: .gold, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("Тестовый режим Pro")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text(L("Видно только в тестовых сборках")).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.85)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("settings-tester-pro")
    }

    private var remindersSubtitle: String {
        ProAccess.isPro && notificationStatus == .denied
            ? L("Уведомления выключены в Настройках")
            : L("Когда и о каких сроках напомним")
    }

    private func refreshNotificationStatus() {
        Task { notificationStatus = await ExpiryReminders.shared.authorizationStatus() }
    }

    /// «Проверить напоминание»: настоящее уведомление о сроке через минуту. Только в тестовых сборках.
    private var reminderTestRow: some View {
        Button { testReminder() } label: {
            BloomRow(icon: "bell.badge", tint: .gold, title: L("Проверить напоминание"),
                     subtitle: reminderTestNote ?? L("Пришлём уведомление о сроке через минуту")) { EmptyView() }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings-test-reminder")
    }

    private func testReminder() {
        guard let target = ExpiryReminders.debugTarget(in: products) else {
            reminderTestNote = L("Сначала добавьте средство")
            return
        }
        Task {
            let scheduled = await ExpiryReminders.shared.scheduleDebug(for: target, after: 60)
            reminderTestNote = scheduled ? L("Придёт через минуту. Сверните приложение") : L("Уведомления выключены в Настройках")
            notificationStatus = await ExpiryReminders.shared.authorizationStatus()
            if scheduled { Haptics.soft() }
        }
    }

    private func restorePurchases() {
        Task {
            switch await store.restore() {
            case .restored:
                Haptics.success()
                UndoCenter.shared.inform(L("Покупки восстановлены"))
            case .nothingFound:
                UndoCenter.shared.inform(L("Покупок не найдено"))
            case .cancelled:
                break
            case .failed:
                UndoCenter.shared.inform(L("Не получилось восстановить покупки. Попробуйте позже"))
            }
        }
    }

    @ViewBuilder private var proTile: some View {
        if scheme == .dark { darkProTile } else { lightProTile }
    }

    /// Плашка Pro ночью (r19, вариант а «ночная дымка»): тёмная карточка с лёгкой сиреневой аурой.
    private var darkProTile: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        let lilac = Color(hex: 0x9C8CFF)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text("Douceur Pro").font(.app(size: 22, weight: .bold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                if let proStatus {
                    Text(proStatus)
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color(hex: 0xE4DCFF))
                        .padding(.horizontal, 11)
                        .frame(height: 28)
                        .background(lilac.opacity(0.28), in: Capsule())
                }
            }
            if let proPlanLine {
                Text(proPlanLine).font(.app(size: 14, weight: .medium)).foregroundStyle(Color.bloomMuted)
                    .padding(.top, 6)
            }
            VStack(alignment: .leading, spacing: 8) {
                darkProPoint(L("Напоминания о сроках годности"))
                darkProPoint(L("Свои разделы и категории"))
                darkProPoint(L("Свои подборки и значки"))
            }
            .padding(.top, 14)
            Button { showPro = true } label: { Text(proButtonTitle) }
                .buttonStyle(DarkProButtonStyle(filled: true))
                .padding(.top, 18)
        }
        .padding(20)
        .background {
            ZStack {
                Color.bloomCard
                // Ночная дымка: глубокая сирень сверху справа и капля синего снизу — без светлой пастели.
                RadialGradient(colors: [Color(hex: 0x7B63D9).opacity(0.42), .clear], center: .topTrailing,
                               startRadius: 0, endRadius: 300)
                RadialGradient(colors: [Color(hex: 0x4F6FD8).opacity(0.22), .clear], center: .bottomLeading,
                               startRadius: 0, endRadius: 260)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(lilac.opacity(0.16), lineWidth: 1))
    }

    private func darkProPoint(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark").accessibilityHidden(true)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color(hex: 0xD6CCFF))
                .frame(width: 22, height: 22)
                .background(Color(hex: 0x9C8CFF).opacity(0.22), in: Circle())
            Text(text).font(.app(size: 15, weight: .medium)).foregroundStyle(Color.bloomInk)
        }
    }

    private var lightProTile: some View {
        // 27.12 (Б2): мягкий градиент «вода» #DDF1F1 → #E4E9FB, без лавандово-розового.
        ShaderTile(shader: .warm, radius: 28, padding: 20) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Douceur Pro").font(.app(size: 22, weight: .bold))
                    Spacer()
                    if let proStatus {
                        Text(proStatus)
                            .font(.app(size: 13, weight: .medium))
                            .foregroundStyle(Color.bloomAccentText)
                            .padding(.horizontal, 11)
                            .frame(height: 28)
                            .background(Color.bloomAccent, in: Capsule())
                    }
                }
                if let proPlanLine {
                    Text(proPlanLine).font(.app(size: 14, weight: .medium)).foregroundStyle(Color.bloomAuraText)
                        .padding(.top, 6)
                }
                VStack(alignment: .leading, spacing: 8) {
                    proPoint(L("Напоминания о сроках годности"))
                    proPoint(L("Свои разделы и категории"))
                    proPoint(L("Свои подборки и значки"))
                }
                .padding(.top, 14)
                Button { showPro = true } label: {
                    Text(proButtonTitle)
                }
                .buttonStyle(BloomPrimaryButtonStyle())
                .padding(.top, 18)
            }
        }
    }

    private func proPoint(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark").accessibilityHidden(true)
                .font(.system(size: 12, weight: .bold))
                .frame(width: 22, height: 22)
                .background(Color.white.opacity(0.7), in: Circle())
            Text(text).font(.app(size: 15, weight: .medium))
        }
        .foregroundStyle(Color.bloomInk)
    }

    // MARK: Строки

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.app(size: 17, weight: .semibold))
            .foregroundStyle(Color.bloomInk)
            .padding(.top, 24)
            .padding(.bottom, 12)
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }

    /// Строка-ссылка. Пока адреса нет — по нажатию справа тихо появляется «Скоро», без системного алерта.
    private func linkRow(_ icon: String, _ tint: BloomTint, _ title: String, _ subtitle: String?, url: URL?) -> some View {
        Button {
            if let url {
                openURL(url) { accepted in
                    // Почта на телефоне не настроена: отдаём адрес, чтобы написать из любого приложения.
                    guard !accepted, url.scheme == "mailto", let email = ProfileLinks.feedbackEmail else { return }
                    UIPasteboard.general.string = email
                    UndoCenter.shared.inform(L("Адрес \(email) скопирован"))
                }
            } else {
                withAnimation(.snappy) { soonRow = title }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    withAnimation(.snappy) { if soonRow == title { soonRow = nil } }
                }
            }
        } label: {
            BloomRow(icon: icon, tint: tint, title: title, subtitle: subtitle) {
                if soonRow == title {
                    Text(L("Скоро"))
                        .font(.app(size: 13, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Color.bloomCanvas, in: Capsule())
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(url == nil ? L("Появится в следующей версии") : "")
    }

    private var backupSubtitle: String {
        guard let date = CloudBackup.lastDate else { return L("Полка сохранится в вашем iCloud") }
        return L("Сохранена \(BloomFormat.daysAgo(date))")
    }

    private var divider: some View {
        Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 48)
    }

    private func rowButton(_ icon: String, _ tint: BloomTint, _ title: String, _ subtitle: String?,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            BloomRow(icon: icon, tint: tint, title: title, subtitle: subtitle) { EmptyView() }
        }
        .buttonStyle(.plain)
    }

    private func rate() {
        if let id = ProfileLinks.appStoreID,
           let url = URL(string: "itms-apps://itunes.apple.com/app/id\(id)?action=write-review") {
            openURL(url)
        } else {
            requestReview()
        }
    }

    private func mailURL(_ email: String) -> URL? {
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = email
        c.queryItems = [URLQueryItem(name: "subject", value: L("Douceur: отзыв (\(versionText))"))]
        return c.url
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Douceur \(version) (\(build))"
    }
}

/// Фото профиля: хранится только на устройстве (Application Support/profile-avatar.jpg).
@MainActor
final class ProfilePhotoStore: ObservableObject {
    static let shared = ProfilePhotoStore()
    @Published private(set) var image: UIImage?

    private var url: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profile-avatar.jpg")
    }

    init() {
        if let url, let data = try? Data(contentsOf: url) { image = UIImage(data: data) }
        // Только для проверки в симуляторе: `-demo-avatar` — фото профиля из демо-картинки.
        if image == nil, ProcessInfo.processInfo.arguments.contains("-demo-avatar") {
            let size = CGSize(width: 300, height: 300)
            image = UIGraphicsImageRenderer(size: size).image { ctx in
                let colors = [UIColor(red: 1, green: 0.55, blue: 0.6, alpha: 1).cgColor,
                              UIColor(red: 0.67, green: 0.51, blue: 1, alpha: 1).cgColor] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil)!
                ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 300, y: 300), options: [])
            }
        }
    }

    func set(_ newImage: UIImage) {
        guard let data = ProductPhoto.prepared(newImage, maxSide: 600, quality: 0.85), let url else { return }
        try? data.write(to: url, options: .atomic)
        image = UIImage(data: data)
    }

    func remove() {
        if let url { try? FileManager.default.removeItem(at: url) }
        image = nil
    }
}

/// Круглый аватар: фото профиля, иначе первая буква имени, а без имени — наш шарик.
struct R24HidesTabBar: ViewModifier {
    var enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.hidesBloomTabBar() } else { content }
    }
}

extension ProfileView {
    var myBrandsSubtitle: String {
        let n = Set(products.filter { $0.isOnShelf && !$0.brand.isEmpty }.map(\.brandKey)).count
        return L("\(n) \(BloomFormat.plural(n, "бренд|бренда|брендов")) на полке, справочник")
    }
}

struct ProfileAvatar: View {
    var name: String
    var size: CGFloat = 44
    var fill: Color = .bloomCard
    @ObservedObject private var photo = ProfilePhotoStore.shared

    private var initial: String? {
        name.trimmingCharacters(in: .whitespacesAndNewlines).first.map { String($0).uppercased() }
    }

    var body: some View {
        Group {
            if let image = photo.image {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .accessibilityLabel(L("Фото профиля"))
            } else {
                // Первая буква имени; без имени — нейтральный человечек (не шарик, чтобы не путать со Спуном).
                if let initial {
                    Text(initial).font(.app(size: size * 0.4, weight: .semibold))
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.4, weight: .medium))
                        .accessibilityHidden(true)
                }
            }
        }
        .foregroundStyle(Color.bloomInk)
        .frame(width: size, height: size)
        .modifier(GlassCircleBackground(enabled: glass && photo.image == nil, fill: fill))
    }

    @Environment(\.headerGlass) private var glass
}

struct AvatarCropSource: Identifiable {
    let id = UUID()
    let image: UIImage
}


/// Кнопка Pro ночью: (а) молочная, как главная; (б) тихая — капсула на ступень светлее карточки.
struct DarkProButtonStyle: ButtonStyle {
    var filled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(size: 17, weight: .semibold))
            .foregroundStyle(filled ? Color.bloomOnAction : Color.bloomInk)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(filled ? Color.bloomAction : Color.bloomPill, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
