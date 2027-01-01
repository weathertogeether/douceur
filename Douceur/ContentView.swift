import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.createdAt) private var debugProducts: [Product]
    /// Только для проверки в симуляторе: -screen card|card-makeup|section|section-makeup|section-empty|expiry|add|add-makeup|
    /// brand-picker|notifications|pro|mood-gallery|spoon-gallery|spoon-props|profile; -open-shade; -open-reminder; -mood morning|day|evening|night.
    /// Эмоция Спуна на главной: -spoon joy|wow|cozy|sleep|yawn|sad|worry|oh|wink|love (с -spoon-live двигается).
    /// Предмет у Спуна на главной: -spoon-prop none|pillow|eyemask|mask|towel|hourglass; галерея предметов: -screen spoon-props.
    /// Подборки: -screen collections|collection-light|collection-dark|cover-light|cover-dark (открываются во вкладке «Полка»).
    /// Экран категории «Сыворотка» на полке: -screen shelf-category.
    /// Тёмная тема для снимков: `-appearance dark` (то же значение, что хранит настройка «Оформление»).
    private let debugScreen: String? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-screen"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }()
    @StateObject private var celebrations = CelebrationCenter.shared
    @ObservedObject private var router = NotificationRouter.shared
    @ObservedObject private var tabBar = TabBarVisibility.shared
    /// Лист «Можно я буду напоминать?» перед системным запросом уведомлений.
    @Bindable private var permissionPrompt = ReminderPermissionPrompt.shared
    @State private var selectedTab: BloomTab = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-tab-shelf") || CollectionScreenArg.opensShelfTab || R24Args.value("-screen") == "shelf-category" { return .shelf }
        // `-screen profile` раньше открывал профиль поверх главной; теперь профиль — вкладка.
        if args.contains("-tab-profile") || R24Args.value("-screen") == "profile" { return .profile }
        if args.contains("-tab-favorites") { return .favorites }
        return .home
    }()
    @State private var showsAdd = false
    @State private var showsWhatsNew = false
    /// Новый телефон: полка пустая, а в iCloud есть копия. Предлагаем вернуть её один раз.
    @State private var foundCopy: ShelfBackup.Info?
    @State private var restoringCopy = false
    @State private var restoreError: String?
    /// Каждое открытие «+» — новая форма с нуля, без прошлого выбора типа (QA run 8, неудобство 7).
    @State private var addSession = UUID()
    /// Нажатие на вкладку открывает её корень с любой глубины: меняем id стека — он пересоздаётся с корня.
    @State private var rootIDs: [BloomTab: Int] = [:]
    /// Карточка, открытая нажатием на уведомление.
    @State private var routed: Product?
    @State private var showsOnboarding: Bool = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-show-onboarding") { return true }
        if args.contains("-ui-testing") { return false }
        return !UserDefaults.standard.bool(forKey: "onboarding-seen")
    }()

    // MARK: Вкладки

    /// iOS 26+: системная панель вкладок. Стекло, линзу и перелив при переходе рисует сама система,
    /// как в ZenHab и Telegram (решение 01.01). На iOS 17–25 системная панель плоская, там остаётся своя.
    @ViewBuilder private var tabs: some View {
        if #available(iOS 26.0, *), !ProcessInfo.processInfo.arguments.contains("-own-tab-bar") {
            systemTabs
        } else {
            ownTabs
        }
    }

    @ViewBuilder private func root(_ tab: BloomTab) -> some View {
        switch tab {
        case .home: AttentionView(openShelf: { selectedTab = .shelf })
        // Полка — сразу список средств.
        case .shelf: R24ShelfView()
        case .favorites: FavoritesView()
        case .profile: NavigationStack { ProfileView(isTab: true) }
        }
    }

    private var ownTabs: some View {
        TabView(selection: $selectedTab) {
            ForEach(BloomTab.allCases, id: \.self) { tab in
                root(tab)
                    .id(rootIDs[tab, default: 0])
                    .tag(tab)
                    .toolbar(.hidden, for: .tabBar)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !tabBar.isHidden {
                BloomTabBar(selection: $selectedTab, onAdd: { showsAdd = true }, onTap: { tab in
                    // Корень вкладки при каждом нажатии: и при переходе из глубины другой вкладки, и при повторном.
                    rootIDs[tab, default: 0] += 1
                })
                    .padding(.bottom, 4)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    /// Место системной панели: четыре вкладки и «+» посередине.
    private enum BarSlot: Hashable { case tab(BloomTab), add }

    /// «+» вкладкой не становится: открывает добавление, выбор остаётся прежним.
    /// Нажатие на вкладку, и повторное тоже, открывает её корень.
    private var barSelection: Binding<BarSlot> {
        Binding(get: { .tab(selectedTab) }, set: { slot in
            switch slot {
            case .add: showsAdd = true
            case .tab(let tab):
                rootIDs[tab, default: 0] += 1
                selectedTab = tab
            }
        })
    }

    @available(iOS 26.0, *)
    private var systemTabs: some View {
        // Экраны, которые прятали свою панель (карточка, подборка, выбор на полке), прячут и системную.
        let bar: Visibility = tabBar.isHiddenByScreen ? .hidden : .visible
        return TabView(selection: barSelection) {
            systemPage(.home, bar: bar)
            systemPage(.shelf, bar: bar)
            // Под чёрной «+»: место в панели, чтобы кнопка стояла ровно посередине.
            Color.bloomCanvas
                // Без подписи: она выглядывала из-под кнопки. Нажимается и читается сама чёрная «+» поверх.
                .tabItem { Image(systemName: "plus") }
                .tag(BarSlot.add)
            systemPage(.favorites, bar: bar)
            systemPage(.profile, bar: bar)
        }
        .tint(Color.bloomTabActive)
        .overlay(alignment: .bottom) {
            if !tabBar.isHidden {
                NeonPlusButton { showsAdd = true }
                    .padding(.bottom, Self.plusLift)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: tabBar.isHidden)
    }

    /// Насколько «+» поднята над нижним краем безопасной зоны, чтобы встать по центру системной панели.
    /// Для подгонки по снимкам: `-plus-lift N`.
    private static let plusLift: CGFloat = {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-plus-lift"), i + 1 < a.count, let v = Double(a[i + 1]) { return CGFloat(v) }
        return -4
    }()

    @available(iOS 26.0, *)
    private func systemPage(_ tab: BloomTab, bar: Visibility) -> some View {
        root(tab)
            .toolbar(bar, for: .tabBar)
            .id(rootIDs[tab, default: 0])
            // Система сама заливает значки панели; у нас заливка только у выбранной вкладки.
            .tabItem {
                Label(tab.title, systemImage: selectedTab == tab ? tab.activeIcon : tab.icon)
                    .environment(\.symbolVariants, .none)
            }
            .tag(BarSlot.tab(tab))
    }

    private func restoreOffered(_ copy: ShelfBackup.Info) {
        restoringCopy = true
        Task {
            do {
                try await CloudBackup.restore(copy)
                // Полка заменена, приложение показывает её с заставки.
                UserDefaults.standard.set(true, forKey: "cloudBackup.offered")
            } catch {
                // Флажок не ставим: при следующем запуске с пустой полкой предложим ещё раз.
                restoreError = error.localizedDescription
            }
            restoringCopy = false
        }
    }

    var body: some View {
        tabs
        .sheet(isPresented: $showsAdd) {
            NavigationStack { AddProductView(prefilledCategory: ProcessInfo.processInfo.arguments.contains("-add-more") ? .serum : nil) }
                .id(addSession)
        }
        .onChange(of: showsAdd) { _, shown in if shown { addSession = UUID() } }
        .task {
            let key = "cloudBackup.offered"
            let launch = ProcessInfo.processInfo.arguments
            guard !launch.contains("-ui-testing"), !UserDefaults.standard.bool(forKey: key) else { return }
            // Даём базе и iCloud пару секунд: полка должна быть пустой на самом деле, а не пока идёт загрузка.
            try? await Task.sleep(for: .seconds(2))
            // Сначала знакомство: предложение не должно его обрывать.
            while showsOnboarding, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(500)) }
            guard !Task.isCancelled else { return }
            guard debugProducts.isEmpty else {
                UserDefaults.standard.set(true, forKey: key)
                return
            }
            if let copy = await CloudBackup.list().first(where: { $0.products > 0 }),
               debugProducts.isEmpty, !showsOnboarding, !showsAdd {
                foundCopy = copy
            }
        }
        .alert(L("В iCloud есть копия полки"), isPresented: Binding(get: { foundCopy != nil }, set: { if !$0 { foundCopy = nil } }),
               presenting: foundCopy) { copy in
            Button(L("Восстановить")) { restoreOffered(copy) }
            Button(L("Не сейчас"), role: .cancel) { UserDefaults.standard.set(true, forKey: "cloudBackup.offered") }
        } message: { copy in
            Text(L("Копия от \(BloomFormat.dateTime(copy.date)), в ней \(BloomFormat.products(copy.products)). Вернуть её на этот телефон? Позже это можно сделать в профиле, в разделе «Копия в iCloud»."))
        }
        // Пока копия загружается, экран закрыт: добавленное в эти минуты пропало бы при замене полки.
        .overlay {
            if restoringCopy {
                ZStack {
                    Color.bloomCanvas.opacity(0.96).ignoresSafeArea()
                    VStack(spacing: 14) {
                        ProgressView().controlSize(.large)
                        Text(L("Загружаем копию из iCloud…"))
                            .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        Text(L("Это может занять пару минут. Не закрывайте приложение."))
                            .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(32)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isModal)
            }
        }
        .alert(L("Не получилось восстановить копию"), isPresented: Binding(get: { restoreError != nil }, set: { if !$0 { restoreError = nil } })) {
            Button(L("Понятно"), role: .cancel) {}
        } message: {
            Text(L("\(restoreError ?? "") Попробовать снова можно в профиле, в разделе «Копия в iCloud»."))
        }
        // Нажатие на виджет: карточка средства с ближайшим сроком или главная.
        .onOpenURL { url in
            guard url.scheme == "douceur" else { return }
            if url.host == "product", let uid = url.pathComponents.dropFirst().first, !uid.isEmpty {
                router.productUID = uid
            } else {
                selectedTab = .home
            }
        }
        .onAppear {
            DemoData.seed(context: modelContext)
            let launch = ProcessInfo.processInfo.arguments
            if launch.contains("-whats-new") {
                showsWhatsNew = true
            } else if !launch.contains("-ui-testing"), WhatsNewSheet.claim(), router.productUID == nil {
                showsWhatsNew = true
            }
            // Для всех пользователей, один раз: прежняя отметка «Беру в поездки» → встроенная подборка «Поездка».
            CollectionMigration.ensureTrip(context: modelContext)
            if DemoData.isEnabled {
                CollectionDemo.seed(context: modelContext, products: (try? modelContext.fetch(FetchDescriptor<Product>())) ?? [])
            }
            // Только для проверки: `-debug-reminder-in N` — разрешение и уведомление о сроке через N секунд.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-debug-reminder-in"), i + 1 < args.count, let seconds = Double(args[i + 1]) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    let all = (try? modelContext.fetch(FetchDescriptor<Product>())) ?? []
                    if let p = all.first(where: { $0.name == "Advanced Snail 96" }) ?? all.first {
                        Task { await ExpiryReminders.shared.scheduleDebug(for: p, after: seconds) }
                    }
                }
            }
            if ProcessInfo.processInfo.arguments.contains("-demo-celebration") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { CelebrationCenter.shared.shelfGrew(to: 10) }
            }
        }
        // Полночь наступила, пока приложение открыто.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            DayClock.shared.refresh()
        }
        // Система сообщает и о полуночи, и о смене часового пояса; таймер подстраховывает, если сообщение не пришло (R19-1).
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            DayClock.shared.refresh()
        }
        .task(id: DayClock.shared.today) {
            guard let next = Calendar.current.date(byAdding: .day, value: 1, to: DayClock.shared.today) else { return }
            while !Task.isCancelled, Date.now < next {
                try? await Task.sleep(for: .seconds(min(max(next.timeIntervalSinceNow, 1), 600)))
            }
            if !Task.isCancelled { DayClock.shared.refresh() }
        }
        .overlay { CelebrationOverlay(center: celebrations) }
        .overlay { debugOverlay }
        .fullScreenCover(isPresented: $showsOnboarding) {
            OnboardingView { showsOnboarding = false }
                // Знакомство всегда светлое (решение 30.12).
                .environment(\.colorScheme, .light)
                .preferredColorScheme(.light)
        }
        // Нажали на уведомление о сроке — открываем карточку этого средства.
        .fullScreenCover(item: $routed) { product in
            NavigationStack { ProductDetailView(product: product) }
        }
        .onReceive(router.$productUID) { uid in openRouted(uid) }
        .sheet(isPresented: $permissionPrompt.isPresented) { ReminderPermissionSheet() }
        .sheet(isPresented: $showsWhatsNew) { WhatsNewSheet() }
        // Pro появился или пропал (покупка, конец подписки, тестовый режим) — напоминания ставим или снимаем сразу.
        .onChange(of: ProAccess.isPro) { _, _ in ExpiryReminders.shared.scheduleSoon(context: modelContext) }
        .tint(Color.bloomInk)
    }
}

extension ContentView {
    /// Открывает карточку из уведомления. Ищем средство прямо в базе (а не в @Query, который при холодном
    /// запуске может быть ещё пуст). Если сверху уже что-то открыто (лист, онбординг, другая карточка),
    /// сначала закрываем это — иначе SwiftUI молча не покажет второй экран поверх.
    private func openRouted(_ uid: String?) {
        guard let uid else { return }
        let descriptor = FetchDescriptor<Product>(predicate: #Predicate { $0.uid == uid })
        guard let product = try? modelContext.fetch(descriptor).first else {
            // Нет такого средства (удалено) — просто открываем приложение.
            router.productUID = nil
            return
        }
        router.productUID = nil
        let presented = Self.topPresentedController() != nil
        if presented {
            permissionPrompt.isPresented = false
            showsAdd = false
            showsWhatsNew = false
            showsOnboarding = false
            routed = nil
            Self.dismissPresented()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (presented ? 0.5 : 0.05)) {
            routed = product
        }
    }

    private static func rootController() -> UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?.rootViewController
    }

    private static func topPresentedController() -> UIViewController? {
        rootController()?.presentedViewController
    }

    private static func dismissPresented() {
        rootController()?.dismiss(animated: false)
    }

    @ViewBuilder var debugOverlay: some View {
        switch debugScreen {
        case "card":
            if let p = debugProducts.first(where: { $0.state == .testing }) ?? debugProducts.first {
                NavigationStack { ProductDetailView(product: p) }
            }
        case "card-name":
            // `-screen card-name -card-name "Noni Toner"` — карточка конкретного средства.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-card-name"), i + 1 < args.count,
               let p = debugProducts.first(where: { $0.name == args[i + 1] }) {
                NavigationStack { ProductDetailView(product: p) }
            }
        case "add-serum":
            NavigationStack { AddProductView(prefilledCategory: .serum) }
        case "card-makeup":
            if let p = debugProducts.first(where: { $0.supportsShade && !$0.shade.isEmpty && $0.state == .testing })
                ?? debugProducts.first(where: { $0.supportsShade }) {
                NavigationStack { ProductDetailView(product: p) }
            }
        case "section-makeup":
            if let s = TaxonomyCatalog.section(id: "makeup-face") {
                NavigationStack { ShelfSectionView(title: s.title, sectionKey: s.id, builtIn: s) }
            }
        case "notifications":
            NotificationsView()
        case "toast-demo":
            // Только для снимков: плашка «Отменить» поверх «Всех средств».
            NavigationStack { ProductListView(title: L("Все средства"), products: debugProducts.filter(\.isOnShelf)) }
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        UndoCenter.shared.offer(L("«Noni Toner» удалено")) {}
                    }
                }
        case "stats":
            NavigationStack { StatsView() }
        case "pro":
            ProInfoView()
        case "mood-gallery":
            VStack(spacing: 24) {
                ForEach(OrbMood.allCases, id: \.self) { m in
                    HStack(spacing: 16) {
                        Text(m.greeting).font(.app(size: 28, weight: .medium))
                        MoodOrb(mood: m, size: 56)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.bloomCanvas)
        case "spoon-gallery":
            // r38: все десять настроений Спуна, только для снимков.
            SpoonGallery()
        case "spoon-props":
            // r38, шаг 2: Спун с предметами (подушка, маски, полотенце, часы), только для снимков.
            SpoonPropsGallery()
        case "add-makeup-face":
            // Первый шаг «+» в макияже лица — видна своя категория со значком.
            NavigationStack { AddProductView(prefilledSection: TaxonomyCatalog.section(id: "makeup-face")) }
        case "add-makeup":
            NavigationStack { AddProductView(prefilledCategory: .lipstick) }
        case "brand-picker":
            NavigationStack { BrandPickerView(selectedBrand: .constant("rhode")) }
        case "section":
            let s = TaxonomyCatalog.sections[0]
            NavigationStack { ShelfSectionView(title: s.title, sectionKey: s.id, builtIn: s) }
        case "section-empty":
            if let s = TaxonomyCatalog.section(id: "makeup-hair") {
                NavigationStack { ShelfSectionView(title: s.title, sectionKey: s.id, builtIn: s) }
            }
        case "expiry":
            NavigationStack { ExpiringProductsView() }
        case "add":
            NavigationStack { AddProductView(prefilledCategory: ProcessInfo.processInfo.arguments.contains("-add-more") ? .serum : nil) }
        case "mascots":
            MascotGallery()
        case "m1":
            ZStack { Color.bloomCard; FlowerShape().fill(Color.pink).frame(width: 80, height: 80) }
        case "m2":
            ZStack { Color.bloomCard; TravelOrb(size: 140) }
        default:
            EmptyView()
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(
            for: [Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, ProductCollection.self],
            inMemory: true
        )
}
