import SwiftUI
import SwiftData

// MARK: - Полка = сразу список средств
// Сверху одна строка «Подборки» (вариант Б, без ленты плиток), сегменты «Все · Уход · Косметичка»,
// второй ряд чипов с зонами (свои категории последними), одна кнопка «сортировка и фильтры»,
// список по категориям в порядке этапов. В шапке две кнопки: поиск и фильтры.

enum R24Segment: Hashable { case all, care, makeup }

enum R24Filter: String, CaseIterable, Hashable {
    case soon, opened, new, gift, review
    var title: String {
        switch self {
        case .soon: "Скоро срок"
        case .opened: "Открыто"
        case .new: "Новое"
        case .gift: "Подарок"
        case .review: "Сделать обзор"
        }
    }
    func matches(_ p: Product) -> Bool {
        switch self {
        case .soon: if let d = p.daysUntilExpiry { return d <= 30 } else { return false }
        case .opened: return !p.isUnopened
        case .new: return p.isUnopened
        case .gift: return p.isBrandGift
        case .review: return p.needsReview
        }
    }
}

enum R24Sort: String, CaseIterable, Hashable {
    case stages, expiry, newest, alpha
    var title: String {
        switch self {
        case .stages: "По этапам ухода"
        case .expiry: "По сроку"
        case .newest: "Сначала новые"
        case .alpha: "По алфавиту"
        }
    }
}

enum R24Layout: Hashable { case list, grid }

enum R24Route: Hashable {
    case group(String)
    case collections
    case collection(String)
    case all
    case refill
    case archive
    case customSections
    case product(String)
}

/// Аргументы запуска для снимков и UI-тестов.
enum R24Args {
    static let args = ProcessInfo.processInfo.arguments
    static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var has: (String) -> Bool = { args.contains($0) }
}

/// Группа списка: встроенный тип или своя категория.
struct R24Group: Identifiable {
    let id: String
    let title: String
    let order: Int
    var products: [Product]
}

enum R24Stage {
    /// Порядок этапов: зоны ухода, затем косметички, внутри зоны — по порядку типов.
    static let order: [ProductCategory: Int] = {
        var result: [ProductCategory: Int] = [:]
        var i = 0
        for section in TaxonomyCatalog.sections {
            for c in section.categories where result[c] == nil { result[c] = i; i += 1 }
        }
        return result
    }()

    static func groups(_ products: [Product], custom: [CustomCategory]) -> [R24Group] {
        var dict: [String: R24Group] = [:]
        for p in products {
            let key: String, title: String, order: Int
            if !p.customCategoryID.isEmpty, let c = custom.first(where: { $0.id == p.customCategoryID }) {
                key = "custom-" + c.id; title = c.title
                let section = TaxonomyCatalog.sections.firstIndex { $0.id == c.sectionKey } ?? 99
                order = 1000 + section
            } else if p.hasCategory, p.category != .other {
                key = p.category.rawValue; title = p.category.title; order = Self.order[p.category] ?? 900
            } else {
                key = "other"; title = "Другое"; order = 5000
            }
            dict[key, default: R24Group(id: key, title: title, order: order, products: [])].products.append(p)
        }
        return dict.values.sorted { $0.order < $1.order }
    }
}

struct R24ShelfView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Query private var customCategories: [CustomCategory]
    @Query(sort: \ProductCollection.createdAt) private var collections: [ProductCollection]
    @Query(sort: \CustomBadge.createdAt) private var badges: [CustomBadge]
    @State private var badgeIDs: Set<String> = []
    @State private var showNewBadge = false

    @State private var path: [R24Route] = []
    @State private var segment: R24Segment = .all
    @State private var zone: String?
    @State private var filters: Set<R24Filter> = []
    @State private var brandKeys: Set<String> = []
    @State private var sort: R24Sort = .stages
    @State private var layout: R24Layout = .list
    @State private var showFilters = false
    @State private var showSearch = false
    @State private var selecting = false
    @State private var selected: Set<String> = []
    @State private var showAddToCollection = false
    @State private var showAddProduct = false
    @State private var didApplyLaunchRoute = false

    private var shelf: [Product] { products.filter(\.isOnShelf) }
    private var archivedCount: Int { products.filter { $0.state.isArchived }.count }
    private var refill: [Product] { Product.refillSorted(products) }
    private var activeCollections: [ProductCollection] { collections.filter { !$0.isArchived } }

    private func inSegment(_ p: Product) -> Bool {
        switch segment {
        case .all: true
        case .care: p.zoneGroup == .care
        case .makeup: p.zoneGroup == .makeup
        }
    }

    private var segmentGroup: BeautyGroup? { segment == .care ? .care : segment == .makeup ? .makeup : nil }

    /// Чипы второго ряда: зоны раздела, затем свои категории.
    private var zoneChips: [(id: String, title: String)] {
        let areas: [BeautyArea] = segmentGroup?.areas ?? [.face, .body, .hair, .eyes, .lips, .brows]
        let present = Set(shelf.filter(inSegment).compactMap(\.category.area))
        var result: [(id: String, title: String)] = []
        result = areas.filter { present.contains($0) || segment != .all }.map { area in
            (id: area.rawValue, title: segmentGroup.map { ShelfSection(group: $0, area: area).shortTitle } ?? area.title)
        }
        let custom = customCategories.filter { c in
            guard let g = segmentGroup else { return true }
            return c.sectionKey.hasPrefix(g.rawValue)
        }
        result += custom.map { (id: "custom-" + $0.id, title: $0.title) }
        return result
    }

    private func inZone(_ p: Product) -> Bool {
        guard let zone else { return true }
        if zone.hasPrefix("custom-") { return "custom-" + p.customCategoryID == zone }
        return p.category.area?.rawValue == zone
    }

    private var visible: [Product] {
        var list = shelf.filter { inSegment($0) && inZone($0) }
        for f in filters { list = list.filter(f.matches) }
        if !brandKeys.isEmpty { list = list.filter { brandKeys.contains($0.brandKey) } }
        if !badgeIDs.isEmpty { list = list.filter { !badgeIDs.isDisjoint(with: $0.customBadgeIDs) } }
        switch sort {
        case .stages: break
        case .expiry: list.sort { ($0.daysUntilExpiry ?? 9999) < ($1.daysUntilExpiry ?? 9999) }
        case .newest: list.sort { $0.createdAt > $1.createdAt }
        case .alpha: list.sort { $0.displayName.localizedCompare($1.displayName) == .orderedAscending }
        }
        return list
    }

    private var soonCount: Int { shelf.filter { ($0.daysUntilExpiry ?? 999) <= 30 }.count }
    private var activeFilterCount: Int { filters.count + badgeIDs.count + (brandKeys.isEmpty ? 0 : 1) + (sort == .stages ? 0 : 1) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.top, 8)
                    if shelf.isEmpty {
                        R24EmptyShelf { showAddProduct = true }.padding(.top, 20)
                    } else {
                        if !selecting {
                            NavigationLink(value: R24Route.collections) { CollectionsShelfRow(collections: activeCollections) }
                                .buttonStyle(.plain)
                                .padding(.top, 18)
                        }
                        segments.padding(.top, 20)
                        zoneRow.padding(.top, 10)
                        if activeFilterCount > 0 { activeFiltersRow.padding(.top, 10) }
                        content.padding(.top, 14).id("list")
                        if !selecting {
                            // Закончившиеся и архив: тихие строки под списком, как на прежней полке.
                            if !refill.isEmpty {
                                quietLink("Пора обновить", count: refill.count, route: .refill)
                                    .accessibilityLabel("Пора обновить: закончились \(BloomFormat.products(refill.count))")
                                    .padding(.top, 16)
                            }
                            if archivedCount > 0 {
                                quietLink("Архив", count: archivedCount, route: .archive)
                                    .padding(.top, refill.isEmpty ? 16 : 10)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, BloomInsets.tabBar)
            }
            .scrollIndicators(.hidden)
            .background { BloomBackground() }
            .overlay(alignment: .top) { StatusBarScrim() }
            .overlay(alignment: .bottom) { if selecting { selectionBar } }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: R24Route.self) { route in
                switch route {
                case .group(let id):
                    let groups = R24Stage.groups(shelf, custom: customCategories)
                    if let g = groups.first(where: { $0.id == id }) {
                        ProductListView(title: g.title, products: g.products, emptyTitle: "Пусто", emptyMessage: "")
                    }
                case .collections:
                    CollectionsListView()
                case .collection(let uid):
                    if let c = collections.first(where: { $0.uid == uid }) { R24CollectionView(collection: c) }
                case .all:
                    ProductListView(title: "Все средства", products: shelf, emptyTitle: "Полка пустая", emptyMessage: "",
                                    showsTestingFilter: true, refillProducts: refill)
                case .refill:
                    RefillListView()
                case .archive:
                    ProductListView(title: "Архив", products: products.filter { $0.state.isArchived }, emptyTitle: "Архив пуст", emptyMessage: "")
                case .customSections:
                    ShelfCustomSectionsView()
                case .product(let uid):
                    // Путь стека типизирован R24Route: ссылка со String молча отбрасывалась, карточка не открывалась.
                    if let p = products.first(where: { $0.uid == uid }) { ProductDetailView(product: p) }
                }
            }
            .sheet(isPresented: $showFilters) {
                R24FilterSheet(filters: $filters, brandKeys: $brandKeys, sort: $sort, layout: $layout,
                               badges: badges, badgeIDs: $badgeIDs, newBadge: { showNewBadge = true },
                               shelf: shelf.filter(inSegment), resultCount: { visible.count },
                               archivedCount: archivedCount,
                               openArchive: { showFilters = false; path.append(.archive) },
                               openSections: { showFilters = false; path.append(.customSections) })
                    .presentationDetents([.large])
            }
            .sheet(isPresented: $showAddToCollection) {
                R24AddToCollectionSheet(productUIDs: Array(selected)) { endSelection() }
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showNewBadge) { R24NewBadgeSheet() }
            .sheet(isPresented: $showAddProduct) { NavigationStack { AddProductView() } }
            .fullScreenCover(isPresented: $showSearch) { NavigationStack { SearchScreen() } }
            .onAppear {
                // Только для снимков и тестов: `-open-search` сразу открывает поиск.
                if R24Args.has("-open-search") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showSearch = true }
                }
            }
            // Подборки могут появиться чуть позже экрана (встроенная «Поездка» создаётся при запуске).
            .onChange(of: collections.count, initial: true) { _, _ in applyLaunchRoute() }
        }
    }

    /// Только для снимков и тестов, один раз за запуск:
    /// `-screen collections|collection-light|collection-dark|cover-light|cover-dark`,
    /// `-shelf-open all|refill|archive|mine`.
    private func applyLaunchRoute() {
        guard !didApplyLaunchRoute, !Self.launchRouteApplied else { return }
        func done(_ route: [R24Route]) {
            didApplyLaunchRoute = true
            Self.launchRouteApplied = true
            path = route
        }
        if CollectionScreenArg.opensShelfTab {
            if CollectionScreenArg.value == "collections" { done([.collections]); return }
            let target = CollectionScreenArg.wantsDarkCover
                ? activeCollections.first { !$0.isBuiltIn && $0.coverIsDark }
                : activeCollections.first(where: \.isBuiltIn)
            // Ждём, пока нужная подборка появится в базе.
            if let target { done([.collections, .collection(target.uid)]) }
            return
        }
        switch R24Args.value("-shelf-open") {
        case "all": done([.all])
        case "refill": done([.refill])
        case "archive": done([.archive])
        case "mine": done([.customSections])
        default: didApplyLaunchRoute = true
        }
    }
    @MainActor private static var launchRouteApplied = false

    private func quietLink(_ title: String, count: Int, route: R24Route) -> some View {
        NavigationLink(value: route) {
            HStack {
                Text(title).font(.app(size: 15, weight: .medium)).foregroundStyle(Color.bloomInk)
                Spacer()
                Text(BloomFormat.products(count)).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
            .padding(.horizontal, 16).frame(height: 48)
            .bloomSurface(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func endSelection() {
        withAnimation(.snappy) { selecting = false; selected = [] }
        TabBarVisibility.shared.show()
    }

    /// «Отметить сегодня» для выбранных: только уже открытые средства; новые не вскрываем молча.
    private func markSelectedUsed() {
        let targets = shelf.filter { selected.contains($0.uid) && !$0.usedToday && !$0.isUnopened }
        guard !targets.isEmpty else { endSelection(); return }
        let before = targets.map { ($0, $0.usageLog, $0.lastUsedAt) }
        targets.forEach { $0.markUsed() }
        try? modelContext.save()
        ExpiryReminders.shared.scheduleSoon(context: modelContext)
        Haptics.soft()
        UndoCenter.shared.offer("Отмечено: \(BloomFormat.products(targets.count))") { [modelContext] in
            for (p, log, last) in before { p.usageLog = log; p.lastUsedAt = last }
            try? modelContext.save()
        }
        endSelection()
    }

    // MARK: Шапка: заголовок и две кнопки

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            if selecting {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Выбрано: \(selected.count)").font(.app(size: 34, weight: .medium)).foregroundStyle(Color.bloomInk)
                }
                Spacer()
                Button { endSelection() } label: {
                    Text("Готово").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.horizontal, 16).frame(height: 44)
                        .bloomSurface(Capsule())
                }
                .buttonStyle(.plain)
            } else {
                Text("Полка")
                    .font(.app(size: 34, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                RoundIconButton(systemName: "magnifyingglass", label: "Поиск по полке") { showSearch = true }
                Button { showFilters = true } label: {
                    RoundIconLabel(systemName: "line.3.horizontal.decrease")
                        .overlay(alignment: .topTrailing) {
                            if activeFilterCount > 0 {
                                Text("\(activeFilterCount)")
                                    .font(.app(size: 11, weight: .bold))
                                    .foregroundStyle(Color.bloomOnInk)
                                    .frame(width: 18, height: 18)
                                    .background(Color.bloomInk, in: Circle())
                                    .offset(x: 2, y: -2)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Сортировка и фильтры")
            }
        }
        .frame(minHeight: 48)
    }

    // MARK: Сегменты и зоны

    private var segments: some View {
        HStack(spacing: 10) {
            BloomChip(title: "Все", isOn: segment == .all) { setSegment(.all) }
            BloomChip(title: "Уход", isOn: segment == .care) { setSegment(.care) }
            BloomChip(title: "Косметичка", isOn: segment == .makeup) { setSegment(.makeup) }
        }
    }

    private func setSegment(_ s: R24Segment) {
        withAnimation(.snappy) { segment = s; zone = nil }
    }

    /// Второй ряд: лёгкие чипы без заливки, выбранный — белая капсула (как «Куплено / Подарок»).
    private var zoneRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 2) {
                zoneChip(id: nil, title: "Все зоны")
                ForEach(zoneChips, id: \.id) { chip in zoneChip(id: chip.id, title: chip.title) }
            }
            .padding(3)
            .padding(.horizontal, 17)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
    }

    private func zoneChip(id: String?, title: String) -> some View {
        let on = zone == id
        return Button { withAnimation(.snappy) { zone = id } } label: {
            Text(title)
                .font(.app(size: 14, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? Color.bloomInk : Color.bloomMuted)
                .padding(.horizontal, 13)
                .frame(height: 34)
                .background(on ? Color.bloomPill : .clear, in: Capsule())
                .shadow(color: on ? Color.bloomShadow.opacity(0.06) : .clear, radius: 4, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var activeFiltersRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                if sort != .stages { removable(sort.title) { sort = .stages } }
                ForEach(R24Filter.allCases.filter(filters.contains), id: \.self) { f in
                    removable(f.title) { filters.remove(f) }
                }
                ForEach(badges.filter { badgeIDs.contains($0.id) }) { b in
                    removable(b.title) { badgeIDs.remove(b.id) }
                }
                if !brandKeys.isEmpty {
                    let names = shelf.filter { brandKeys.contains($0.brandKey) }.map(\.brand)
                    removable(Set(names).count == 1 ? names[0] : "Бренды: \(brandKeys.count)") { brandKeys = [] }
                }
                Button("Сбросить") { withAnimation(.snappy) { filters = []; badgeIDs = []; brandKeys = []; sort = .stages } }
                    .font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                    .padding(.horizontal, 6)
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
    }

    private func removable(_ title: String, remove: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { remove() } } label: {
            HStack(spacing: 6) {
                Text(title).font(.app(size: 13, weight: .medium))
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 12).frame(height: 30)
            .bloomSurface(Capsule())
            .overlay(Capsule().strokeBorder(Color.bloomInk.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Список

    @ViewBuilder private var content: some View {
        let list = visible
        if list.isEmpty {
            R24EmptyFilter { withAnimation(.snappy) { filters = []; brandKeys = []; zone = nil } }
        } else if sort == .stages {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(R24Stage.groups(list, custom: customCategories)) { g in
                    VStack(alignment: .leading, spacing: 8) {
                        NavigationLink(value: R24Route.group(g.id)) {
                            HStack(spacing: 6) {
                                Text(g.title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                Text("· \(g.products.count)").font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                                Spacer()
                            }
                            .padding(.horizontal, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(g.title), \(BloomFormat.products(g.products.count)). Открыть категорию")
                        .id(g.id)
                        items(g.products)
                    }
                }
            }
        } else {
            items(list)
        }
    }

    @ViewBuilder private func items(_ list: [Product]) -> some View {
        switch layout {
        case .list:
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.uid) { i, p in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, selecting ? 98 : 66) }
                    cell(p) { R24ProductRow(product: p, selecting: selecting, isSelected: selected.contains(p.uid), badge: firstBadge(p)) }
                }
            }
            .padding(.horizontal, 12)
            .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
        case .grid:
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(list, id: \.uid) { p in
                    cell(p) { R24ProductTile(product: p, selecting: selecting, isSelected: selected.contains(p.uid)) }
                }
            }
        }
    }

    /// Один значок в строке: свой значок, затем «Обзор», затем «Подарок».
    private func firstBadge(_ p: Product) -> R24BadgeChip.Model? {
        if let b = badges.first(where: { p.customBadgeIDs.contains($0.id) }) {
            return .init(title: b.title, icon: b.systemImage, tint: BloomTint.stable(for: b.title))
        }
        if p.needsReview { return .init(title: "Обзор", icon: "video", tint: .peach) }
        if p.isBrandGift { return .init(title: "Подарок", icon: "gift", tint: .pink) }
        return nil
    }

    /// Нажатие — карточка (или отметка в режиме выбора); долгое нажатие — режим выбора.
    @ViewBuilder private func cell<C: View>(_ p: Product, @ViewBuilder label: () -> C) -> some View {
        if selecting {
            Button {
                if selected.contains(p.uid) { selected.remove(p.uid) } else { selected.insert(p.uid) }
                Haptics.selection()
            } label: { label() }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: R24Route.product(p.uid)) { label() }
                .buttonStyle(.plain)
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                    Haptics.selection()
                    withAnimation(.snappy) { selecting = true; selected = [p.uid] }
                    TabBarVisibility.shared.hide()
                })
        }
    }

    private var selectionBar: some View {
        HStack(spacing: 10) {
            // «Поездка» бесплатна, поэтому лист открыт всем; свои подборки внутри отмечены как Pro.
            Button { showAddToCollection = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.stack.3d.up").font(.system(size: 15, weight: .semibold))
                    Text("В подборку").font(.app(size: 17, weight: .semibold))
                }
                .foregroundStyle(Color.bloomOnAction)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Color.bloomAction, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selected.isEmpty)
            Button { markSelectedUsed() } label: {
                Image(systemName: "checkmark").font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 56, height: 56)
                    .bloomSurface(Circle())
                    .bloomCardShadow()
            }
            .buttonStyle(.plain)
            .disabled(selected.isEmpty)
            .accessibilityLabel("Отметить сегодня")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}

// MARK: - Чип Pro

/// Лаймовый «Pro» (лайм только на «Отметить», «Pro» и «Внимание»).
struct R24ProChip: View {
    var body: some View {
        Text("Pro").font(.app(size: 11, weight: .bold))
            .foregroundStyle(Color(hex: DarkTheme.limeTextHex))
            .padding(.horizontal, 8).frame(height: 22)
            .background(Color(hex: DarkTheme.limeHex), in: Capsule())
            .accessibilityLabel("Функция Pro")
    }
}

// MARK: - Строка и плитка средства

/// Срок словами: лайм только когда горит (≤7 дней), вышел — мягкий красный, иначе серым.
struct R24ExpiryLabel: View {
    let product: Product
    var compact = false

    var body: some View {
        if let days = product.daysUntilExpiry {
            let tone = product.expiryTone
            let text: String = {
                if days < 0 { return "срок вышел" }
                if days == 0 { return "последний день" }
                if days <= 30 { return "ещё \(days) \(BloomFormat.days(days))" }
                if let d = product.effectiveExpiry { return "до \(BloomFormat.dayMonthShort(d))" }
                return ""
            }()
            let filled = tone == .soon || tone == .expired
            Text(text)
                .font(.app(size: compact ? 11 : 12, weight: .semibold))
                .foregroundStyle(tone.foreground)
                .lineLimit(1)
                .padding(.horizontal, filled ? 8 : 0)
                .frame(height: compact ? 20 : 24)
                .background(tone.background, in: Capsule())
        }
    }
}

struct R24RemainingBar: View {
    let product: Product
    var width: CGFloat = 54

    var body: some View {
        if product.isUnopened {
            Text("новое, не вскрыто").font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
        } else {
            HStack(spacing: 6) {
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.bloomLine)
                    Capsule().fill(Color.bloomInk.opacity(0.55))
                        .frame(width: width * CGFloat(product.remainingPercent) / 100)
                }
                .frame(width: width, height: 4)
                Text("осталось \(product.remainingPercent)%").font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Осталось \(product.remainingPercent) процентов")
        }
    }
}

struct R24SelectMark: View {
    var isOn: Bool
    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 22, weight: .regular))
            .foregroundStyle(isOn ? Color.bloomInk : Color.bloomChevron)
            .accessibilityLabel(isOn ? "Выбрано" : "Не выбрано")
    }
}

/// Компактная строка: 62 pt, на экран входит 9–10 средств.
struct R24ProductRow: View {
    let product: Product
    var selecting = false
    var isSelected = false
    var badge: R24BadgeChip.Model? = nil

    var body: some View {
        HStack(spacing: 10) {
            if selecting { R24SelectMark(isOn: isSelected).frame(width: 26) }
            ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 12)
                .overlay(alignment: .bottomTrailing) {
                    // Не больше одного значка: сердце важнее остальных.
                    if product.isFavorite {
                        Image(systemName: "heart.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(Color.heartOn)
                            .frame(width: 18, height: 18).bloomSurface(Circle())
                            .offset(x: 4, y: 4)
                    }
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(product.displayName)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(product.brand.isEmpty ? product.category.title : product.brand)
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                    if let badge { R24BadgeChip(model: badge) }
                }
                R24RemainingBar(product: product).padding(.top, 2)
            }
            Spacer(minLength: 6)
            R24ExpiryLabel(product: product)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}

/// Плитка сетки: три в ряд.
struct R24ProductTile: View {
    let product: Product
    var selecting = false
    var isSelected = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ProductThumb(product: product, size: CGSize(width: 96, height: 96), radius: 16)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .topLeading) {
                    if let days = product.daysUntilExpiry, days <= 7 {
                        R24ExpiryLabel(product: product, compact: true).padding(6)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if selecting {
                        R24SelectMark(isOn: isSelected).bloomSurface(Circle()).padding(6)
                    } else if product.isFavorite {
                        Image(systemName: "heart.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Color.heartOn)
                            .frame(width: 22, height: 22).bloomSurface(Circle()).padding(6)
                    }
                }
            Text(product.displayName)
                .font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .lineLimit(2, reservesSpace: true)
            Text(product.brand).font(.app(size: 11)).foregroundStyle(Color.bloomMuted).lineLimit(1)
            if !product.isUnopened {
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.bloomLine)
                    GeometryReader { g in
                        Capsule().fill(Color.bloomInk.opacity(0.55)).frame(width: g.size.width * CGFloat(product.remainingPercent) / 100)
                    }
                }
                .frame(height: 3).padding(.top, 2)
                Text("осталось \(product.remainingPercent)%").font(.app(size: 11)).foregroundStyle(Color.bloomMuted)
            } else {
                Text("новое").font(.app(size: 11)).foregroundStyle(Color.bloomMuted).padding(.top, 5)
            }
        }
        .padding(8)
        .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            if selecting, isSelected {
                RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.bloomInk, lineWidth: 1.5)
            }
        }
    }
}

// MARK: - Пустые состояния со Спуном

struct R24EmptyShelf: View {
    var add: () -> Void = {}
    var body: some View {
        VStack(spacing: 14) {
            MoodOrb(mood: .day, size: 72)
            Text("Полка пока пуста").font(.app(size: 20, weight: .semibold)).foregroundStyle(Color.bloomInk)
            Text("Начните с названия, остальное Спун подскажет. Срок годности, остаток и подборки появятся здесь.")
                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: add) {
                Text("Добавить первое средство").font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomOnAction)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.bloomAction, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            VStack(alignment: .leading, spacing: 10) {
                hint("drop", "Уход и косметичка в одном списке")
                hint("calendar", "Напомним, когда срок подходит к концу")
                hint("square.stack.3d.up", "Подборки под поездку или образ")
            }
            .padding(.top, 10)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .bloomSurface(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func hint(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 14, weight: .medium)).foregroundStyle(Color.bloomMuted).frame(width: 22)
            Text(text).font(.app(size: 14)).foregroundStyle(Color.bloomMuted)
            Spacer(minLength: 0)
        }
    }
}

struct R24EmptyFilter: View {
    var reset: () -> Void
    var body: some View {
        HStack(spacing: 14) {
            MoodOrb(mood: .evening, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text("Ничего не нашлось").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text("С такими фильтрами пусто. Спун поискал везде.").font(.app(size: 14)).foregroundStyle(Color.bloomMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Сбросить фильтры", action: reset)
                    .font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - Сортировка и фильтры одной кнопкой

struct R24FilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var filters: Set<R24Filter>
    @Binding var brandKeys: Set<String>
    @Binding var sort: R24Sort
    @Binding var layout: R24Layout
    var badges: [CustomBadge] = []
    @Binding var badgeIDs: Set<String>
    var newBadge: () -> Void = {}
    let shelf: [Product]
    let resultCount: () -> Int
    let archivedCount: Int
    let openArchive: () -> Void
    let openSections: () -> Void
    @State private var showsAllBrands = false

    private var brands: [(key: String, name: String, count: Int)] {
        Dictionary(grouping: shelf.filter { !$0.brand.isEmpty }, by: \.brandKey)
            .map { (key: $0.key, name: $0.value[0].brand, count: $0.value.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    title("Вид")
                    BloomSegmented(options: [(R24Layout.list, "Список"), (.grid, "Сетка")], selection: $layout)

                    title("Сортировка")
                    VStack(spacing: 0) {
                        ForEach(R24Sort.allCases, id: \.self) { s in
                            if s != .stages { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                            Button { sort = s } label: {
                                HStack {
                                    Text(s.title).font(.app(size: 16)).foregroundStyle(Color.bloomInk)
                                    Spacer()
                                    if sort == s { Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk) }
                                }
                                .frame(height: 48).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    title("Показать")
                    R24Flow(spacing: 8) {
                        ForEach([R24Filter.soon, .opened, .new], id: \.self) { f in
                            BloomChip(title: f.title, isOn: filters.contains(f)) {
                                if filters.contains(f) { filters.remove(f) } else { filters.insert(f) }
                            }
                        }
                    }

                    // Значки на полке живут только здесь, в фильтре.
                    title("Значки")
                    R24Flow(spacing: 8) {
                        ForEach([R24Filter.gift, .review], id: \.self) { f in
                            badgeChip(f == .gift ? "gift" : "video", f.title, f == .gift ? .pink : .peach, filters.contains(f)) {
                                if filters.contains(f) { filters.remove(f) } else { filters.insert(f) }
                            }
                        }
                        ForEach(badges) { b in
                            badgeChip(b.systemImage, b.title, BloomTint.stable(for: b.title), badgeIDs.contains(b.id)) {
                                if badgeIDs.contains(b.id) { badgeIDs.remove(b.id) } else { badgeIDs.insert(b.id) }
                            }
                        }
                        Button(action: newBadge) {
                            HStack(spacing: 5) {
                                Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                                Text("Свой значок").font(.app(size: 14, weight: .medium))
                            }
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 14).frame(height: 38)
                            .overlay(Capsule().strokeBorder(Color.bloomMuted.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                        }
                        .buttonStyle(.plain)
                    }

                    title("Бренд")
                    VStack(spacing: 0) {
                        ForEach(Array(brands.prefix(showsAllBrands ? brands.count : 7).enumerated()), id: \.element.key) { i, b in
                            if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                            Button {
                                if brandKeys.contains(b.key) { brandKeys.remove(b.key) } else { brandKeys.insert(b.key) }
                            } label: {
                                HStack {
                                    Text(b.name).font(.app(size: 16)).foregroundStyle(Color.bloomInk)
                                    Text("\(b.count)").font(.app(size: 14)).foregroundStyle(Color.bloomMuted)
                                    Spacer()
                                    Image(systemName: brandKeys.contains(b.key) ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20)).foregroundStyle(brandKeys.contains(b.key) ? Color.bloomInk : Color.bloomChevron)
                                }
                                .frame(height: 46).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        if brands.count > 7, !showsAllBrands {
                            Rectangle().fill(Color.bloomLine).frame(height: 1)
                            Button { withAnimation(.snappy) { showsAllBrands = true } } label: {
                                HStack {
                                    Text("Все бренды · \(brands.count)").font(.app(size: 15, weight: .medium)).foregroundStyle(Color.bloomInk)
                                    Spacer()
                                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                                }
                                .frame(height: 46).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    title("Ещё")
                    VStack(spacing: 0) {
                        moreRow("Свои разделы", nil, action: openSections)
                        Rectangle().fill(Color.bloomLine).frame(height: 1)
                        moreRow("Архив", archivedCount > 0 ? "\(archivedCount)" : nil, action: openArchive)
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 100)
            }
            .background(Color.bloomCanvas)
            .safeAreaInset(edge: .bottom) {
                Button { dismiss() } label: {
                    Text("Показать \(BloomFormat.products(resultCount()))").font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(Color.bloomOnAction)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Color.bloomAction, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8)
                .background(Color.bloomCanvas.opacity(0.96))
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Сортировка и фильтры").font(.app(size: 17, weight: .semibold))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Сбросить") { filters = []; badgeIDs = []; brandKeys = []; sort = .stages }
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func badgeChip(_ icon: String, _ text: String, _ tint: BloomTint, _ on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                Text(text).font(.app(size: 14, weight: on ? .semibold : .medium))
            }
            .foregroundStyle(on ? Color.bloomOnInk : tint.ink)
            .padding(.horizontal, 14).frame(height: 38)
            .background(on ? Color.bloomInk : tint.soft, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func title(_ t: String) -> some View {
        Text(t).font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomMuted)
            .padding(.top, 22).padding(.bottom, 8).padding(.leading, 4)
    }

    private func moreRow(_ title: String, _ trailing: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.app(size: 16)).foregroundStyle(Color.bloomInk)
                Spacer()
                if let trailing { Text(trailing).font(.app(size: 14)).foregroundStyle(Color.bloomMuted) }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
            .frame(height: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Простой перенос чипов по строкам.
struct R24Flow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing; row = max(row, size.height)
        }
        return CGSize(width: width, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing; row = max(row, size.height)
        }
    }
}

/// Значок: маленький цветной чип с иконкой («какое оно для меня?»). Подборки так не выглядят.
struct R24BadgeChip: View {
    struct Model { let title: String; let icon: String; let tint: BloomTint }
    let model: Model
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: model.icon).font(.system(size: 9, weight: .semibold))
            Text(model.title).font(.app(size: 11, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(model.tint.ink)
        .padding(.horizontal, 7).frame(height: 20)
        .background(model.tint.soft, in: Capsule())
    }
}
