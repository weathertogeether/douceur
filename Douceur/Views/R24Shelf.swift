import SwiftUI
import SwiftData

// MARK: - Полка = сразу список средств
// Сверху одна строка «Подборки», переключатель «Все · Уход · Косметичка».
// «Все»: счётчик и все средства плиткой в два столбца, без деления на категории.
// «Уход» и «Косметичка»: строка зон текстом, лента карточек категорий, счётчик и та же плитка.
// Средства одной категории списком видны только на экране категории (`R24CategoryView`).
// В шапке две кнопки: поиск и «сортировка и фильтры».

enum R24Segment: Hashable { case all, care, makeup }

enum R24Filter: String, CaseIterable, Hashable {
    case soon, opened, new, gift, review
    var title: String {
        switch self {
        case .soon: L("Скоро срок")
        case .opened: L("Открыто")
        case .new: L("Новое")
        case .gift: L("Подарок")
        case .review: L("Сделать обзор")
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
        case .stages: L("По этапам ухода")
        case .expiry: L("По сроку")
        case .newest: L("Сначала новые")
        case .alpha: L("По алфавиту")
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
    /// Значок категории (SF Symbol).
    var icon: String = "drop"
    /// «Уход» или «Косметичка» для подписи на экране категории; пусто, если раздел неизвестен.
    var section: String = ""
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
            let key: String, title: String, order: Int, icon: String, section: String
            if !p.customCategoryID.isEmpty, let c = custom.first(where: { $0.id == p.customCategoryID }) {
                key = "custom-" + c.id; title = c.title
                let index = TaxonomyCatalog.sections.firstIndex { $0.id == c.sectionKey } ?? 99
                order = 1000 + index
                icon = c.symbol.isEmpty ? CategoryIcons.fallback : c.symbol
                section = BeautyGroup.allCases.first { c.sectionKey.hasPrefix($0.rawValue) }.map(sectionTitle) ?? ""
            } else if p.hasCategory, p.category != .other {
                key = p.category.rawValue; title = p.category.title; order = Self.order[p.category] ?? 900
                icon = p.category.iconName
                section = sectionTitle(p.zoneGroup)
            } else {
                // «Другое» у ухода и у косметички раздельно: на экране категории не смешиваются.
                key = "other-" + p.zoneGroup.rawValue; title = L("Другое"); order = 5000
                icon = ProductCategory.other.iconName
                section = sectionTitle(p.zoneGroup)
            }
            dict[key, default: R24Group(id: key, title: title, order: order, icon: icon, section: section, products: [])]
                .products.append(p)
        }
        return dict.values.sorted { $0.order != $1.order ? $0.order < $1.order : $0.title < $1.title }
    }

    static func sectionTitle(_ group: BeautyGroup) -> String {
        switch group {
        case .care: L("Уход")
        case .makeup: L("Косметичка")
        default: ""
        }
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
    @State private var layout: R24Layout = .grid
    @State private var showFilters = false
    @State private var showSearch = false
    @State private var selecting = false
    /// Плитка, с которой долгим нажатием включили режим выбора, и когда это было.
    @State private var longPressed: (uid: String, at: Date)?
    @State private var selected: Set<String> = []
    @State private var showAddToCollection = false
    @State private var showAddProduct = false
    @State private var showNewZoneCategory = false
    /// Зона, внутри которой создаётся своя категория.
    @State private var nestedCreation: NestedCreation?
    private struct NestedCreation: Identifiable { let id: String }
    @State private var showZonePro = false
    @State private var zoneCategoryToEdit: CustomCategory?
    @State private var didApplyLaunchRoute = false

    private var shelf: [Product] { products.filter(\.isOnShelf) }
    private var archivedCount: Int { products.filter { $0.state.isArchived }.count }
    private var refill: [Product] { Product.refillSorted(products) }
    private var activeCollections: [ProductCollection] { collections.filter { !$0.isArchived } }

    private func inSegment(_ p: Product) -> Bool {
        switch segment {
        case .all: true
        case .care: group(of: p) == .care
        case .makeup: group(of: p) == .makeup
        }
    }

    /// Раздел средства. У своей категории он записан в ней самой, тип такого средства раздела не знает.
    private func group(of p: Product) -> BeautyGroup {
        guard let c = customCategories.first(where: { $0.id == p.customCategoryID }) else { return p.zoneGroup }
        return BeautyGroup.allCases.first { c.sectionKey.hasPrefix($0.rawValue + "-") } ?? p.zoneGroup
    }

    /// Ключ открытой зоны («care-face»), если выбрана именно зона, а не «Все средства» и не своя категория.
    private var openZoneKey: String? {
        guard let group = segmentGroup, let area = zone.flatMap({ BeautyArea(rawValue: $0) }) else { return nil }
        return ShelfSection(group: group, area: area).id
    }

    /// Свои категории внутри открытой зоны.
    private var nestedCustom: [CustomCategory] {
        guard let key = openZoneKey else { return [] }
        return customCategories.filter { $0.insideZone && $0.sectionKey == key }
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
            // Категории внутри зон стоят в ленте своей зоны, а не в одном ряду с зонами.
            guard !c.insideZone else { return false }
            guard let g = segmentGroup else { return true }
            return c.sectionKey.hasPrefix(g.rawValue)
        }
        result += custom.map { (id: "custom-" + $0.id, title: $0.title) }
        return result
    }

    private func inZone(_ p: Product) -> Bool {
        guard let zone else { return true }
        if zone.hasPrefix("custom-") { return "custom-" + p.customCategoryID == zone }
        if nestedCustom.contains(where: { $0.id == p.customCategoryID }) { return true }
        // «Другое» этой зоны: сюда попадают и средства удалённой своей категории.
        if p.category == .other, p.customCategoryID.isEmpty, let key = openZoneKey, p.otherSectionKey == key { return true }
        return p.category.area?.rawValue == zone
    }

    private var visible: [Product] {
        var list = shelf.filter { inSegment($0) && inZone($0) }
        for f in filters { list = list.filter(f.matches) }
        if !brandKeys.isEmpty { list = list.filter { brandKeys.contains($0.brandKey) } }
        if !badgeIDs.isEmpty { list = list.filter { !badgeIDs.isDisjoint(with: $0.customBadgeIDs) } }
        switch sort {
        // Порядок этапов ухода, но одним списком, без заголовков категорий.
        case .stages: list = R24Stage.groups(list, custom: customCategories).flatMap(\.products)
        case .expiry: list.sort { ($0.daysUntilExpiry ?? 9999) < ($1.daysUntilExpiry ?? 9999) }
        case .newest: list.sort { $0.createdAt > $1.createdAt }
        case .alpha: list.sort { $0.displayName.localizedCompare($1.displayName) == .orderedAscending }
        }
        return list
    }

    /// Категории выбранного раздела и зоны, в которых есть средства (без учёта фильтров: число совпадает с экраном категории).
    private var ribbonGroups: [R24Group] {
        let filled = R24Stage.groups(shelf.filter { inSegment($0) && inZone($0) }, custom: customCategories)
        // Своя категория видна в зоне сразу после создания, ещё пустая.
        let empty = nestedCustom.filter { c in !filled.contains { $0.id == "custom-" + c.id } }.map { c in
            R24Group(id: "custom-" + c.id, title: c.title, order: 1000,
                     icon: c.symbol.isEmpty ? CategoryIcons.fallback : c.symbol, products: [])
        }
        return filled + empty
    }

    private var soonCount: Int { shelf.filter { ($0.daysUntilExpiry ?? 999) <= 30 }.count }
    private var activeFilterCount: Int { filters.count + badgeIDs.count + (brandKeys.isEmpty ? 0 : 1) + (sort == .stages ? 0 : 1) }

    @State private var headerUnderClock = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.top, 8)
                        // Подложка под часами — только когда заголовок уехал под них: в покое там фон полки.
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).minY < 56 } action: { headerUnderClock = $0 }
                    if shelf.isEmpty {
                        R24EmptyShelf { showAddProduct = true }.padding(.top, 20)
                    } else {
                        if !selecting {
                            NavigationLink(value: R24Route.collections) { CollectionsShelfRow(collections: activeCollections) }
                                .buttonStyle(.plain)
                                .padding(.top, 18)
                        }
                        segments.padding(.top, 18)
                        if segment != .all {
                            zoneRow.padding(.top, 8)
                            if !ribbonGroups.isEmpty || openZoneKey != nil { categoryRibbon.padding(.top, 6) }
                        }
                        if activeFilterCount > 0 { activeFiltersRow.padding(.top, 12) }
                        content.padding(.top, 14).id("list")
                        if !selecting {
                            // Закончившиеся и архив: тихие строки под списком, как на прежней полке.
                            if !refill.isEmpty {
                                quietLink(L("Пора обновить"), count: refill.count, route: .refill)
                                    .accessibilityLabel(L("Пора обновить: \(BloomFormat.products(refill.count))"))
                                    .padding(.top, 16)
                            }
                            if archivedCount > 0 {
                                quietLink(L("Архив"), count: archivedCount, route: .archive)
                                    .padding(.top, refill.isEmpty ? 16 : 10)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, BloomInsets.tabBar)
                // r50: за заголовком и подборками размытый гель, к списку уходит в фон.
                .background(alignment: .top) { TopBackdrop { ShelfCalmBackdrop() }.frame(height: 250) }
            }
            .scrollIndicators(.hidden)
            .background { BloomBackground() }
            .overlay(alignment: .top) { StatusBarScrim().opacity(headerUnderClock ? 1 : 0).animation(.easeOut(duration: 0.15), value: headerUnderClock) }
            .overlay(alignment: .bottom) { if selecting { selectionBar } }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: R24Route.self) { route in
                switch route {
                case .group(let id):
                    R24CategoryView(groupID: id)
                case .collections:
                    CollectionsListView()
                case .collection(let uid):
                    if let c = collections.first(where: { $0.uid == uid }) { R24CollectionView(collection: c) }
                case .all:
                    ProductListView(title: L("Все средства"), products: shelf, emptyTitle: L("Полка пустая"), emptyMessage: "",
                                    showsTestingFilter: true, refillProducts: refill)
                case .refill:
                    RefillListView()
                case .archive:
                    ProductListView(title: L("Архив"), products: products.filter { $0.state.isArchived }, emptyTitle: L("Архив пуст"), emptyMessage: "")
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
            .sheet(isPresented: $showNewZoneCategory) {
                SubcategoryEditorSheet(mode: .create(sectionKey: newZoneSectionKey), onSaved: { created in
                    withAnimation(.snappy) { zone = "custom-" + created.id }
                })
            }
            .sheet(item: $nestedCreation) { target in
                SubcategoryEditorSheet(mode: .create(sectionKey: target.id, insideZone: true))
            }
            .sheet(item: $zoneCategoryToEdit) { custom in
                SubcategoryEditorSheet(mode: .edit(custom), onDelete: { category in
                    if zone == "custom-" + category.id { zone = nil }
                    CustomTaxonomy.deleteWithUndo(category: category, products: products, context: modelContext)
                })
            }
            .sheet(isPresented: $showZonePro) {
                ProLimitSheet.customCategories
            }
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
    /// `-screen collections|collection-light|collection-dark|cover-light|cover-dark|shelf-category`,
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
                : R24Args.value("-screen") == "cover-light"
                    ? activeCollections.first { !$0.coverIsDark } ?? activeCollections.first(where: \.isBuiltIn)
                    : activeCollections.first(where: \.isBuiltIn)
            // Ждём, пока нужная подборка появится в базе.
            if let target { done([.collections, .collection(target.uid)]) }
            return
        }
        // Экран категории «Сыворотка» поверх раздела «Уход».
        if R24Args.value("-screen") == "shelf-category" {
            segment = .care
            done([.group(ProductCategory.serum.rawValue)])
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
                Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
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
        // Новые средства группой не вскрываем: от даты вскрытия считается срок. Но говорим об этом (R18-2).
        let skipped = shelf.filter { selected.contains($0.uid) && $0.isUnopened }.count
        guard !targets.isEmpty else {
            UndoCenter.shared.inform(skipped > 0 ? L("Новые средства сначала откройте в карточке") : L("Уже отмечено сегодня"))
            if skipped == 0 { endSelection() }
            return
        }
        let before = targets.map { ($0, $0.usageLog, $0.lastUsedAt) }
        targets.forEach { $0.markUsed() }
        try? modelContext.save()
        ExpiryReminders.shared.scheduleSoon(context: modelContext)
        Haptics.soft()
        UndoCenter.shared.offer(L("Отмечено: \(BloomFormat.products(targets.count))") + (skipped > 0 ? L(". Новые пропущены: \(skipped)") : "")) { [modelContext] in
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
                    Text(L("Выбрано: \(selected.count)")).font(.app(size: 34, weight: .medium)).foregroundStyle(Color.bloomInk)
                }
                Spacer()
                Button { endSelection() } label: {
                    Text(L("Готово")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.horizontal, 16).frame(height: 44)
                        .bloomSurface(Capsule())
                }
                .buttonStyle(.plain)
            } else {
                Text(L("Полка"))
                    .font(.app(size: 34, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                RoundIconButton(systemName: "magnifyingglass", label: L("Поиск по полке")) { showSearch = true }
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
                .accessibilityLabel(L("Сортировка и фильтры"))
            }
        }
        .frame(minHeight: 48)
    }

    // MARK: Сегменты и зоны

    /// Один переключатель разделов вместо трёх кнопок-пилюль.
    private var segments: some View {
        BloomSwitch(options: [(R24Segment.all, L("Все")), (.care, L("Уход")), (.makeup, L("Косметичка"))],
                    selection: Binding(get: { segment }, set: { segment = $0; zone = nil }))
    }

    /// Зоны раздела строкой текста: выбранная тёмная, остальные серые, без подложек.
    private var zoneRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                zoneChip(id: nil, title: L("Все средства"))
                ForEach(zoneChips, id: \.id) { chip in
                    if let custom = customCategories.first(where: { "custom-" + $0.id == chip.id }) {
                        // Свою категорию можно изменить или удалить долгим нажатием.
                        zoneChip(id: chip.id, title: chip.title)
                            .contextMenu {
                                Button(L("Изменить"), systemImage: "pencil") { zoneCategoryToEdit = custom }
                                Button(L("Удалить"), systemImage: "trash", role: .destructive) { deleteCustom(custom) }
                            }
                    } else {
                        zoneChip(id: chip.id, title: chip.title)
                    }
                }
                if segmentGroup != nil { newZoneChip }
            }
            .padding(.horizontal, 11)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
    }

    /// «+ Новое» в конце строки: своя категория в этом разделе (Pro).
    private var newZoneChip: some View {
        Button {
            if ProAccess.isPro { showNewZoneCategory = true } else { showZonePro = true }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "plus").font(.system(size: 11, weight: .bold)).accessibilityHidden(true)
                Text(L("Новое##чип")).font(.app(size: 14, weight: .semibold))
                if !ProAccess.isPro { ProTag() }
            }
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 9)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ProAccess.isPro ? L("Новая категория") : L("Новая категория, функция Pro"))
    }

    /// Куда попадёт новая категория: в выбранную зону, иначе в первую зону раздела.
    private var newZoneSectionKey: String {
        let group = segmentGroup ?? .care
        let area = zone.flatMap { BeautyArea(rawValue: $0) }.flatMap { group.areas.contains($0) ? $0 : nil } ?? group.areas.first ?? .face
        return ShelfSection(group: group, area: area).id
    }

    private func zoneChip(id: String?, title: String) -> some View {
        let on = zone == id
        return Button { withAnimation(.snappy) { zone = id } } label: {
            Text(title)
                .font(.app(size: 14, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? Color.bloomInk : Color.bloomMuted)
                .padding(.horizontal, 9)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func deleteCustom(_ custom: CustomCategory) {
        if zone == "custom-" + custom.id { zone = nil }
        CustomTaxonomy.deleteWithUndo(category: custom, products: products, context: modelContext)
    }

    /// «+ Новое» в конце ленты зоны: своя категория рядом с типами («Сыворотка», «Крем»).
    private var newNestedCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.system(size: 15, weight: .semibold)).accessibilityHidden(true)
                if !ProAccess.isPro { ProTag() }
            }
            .frame(height: 20, alignment: .leading)
            Spacer(minLength: 10)
            Text(L("Новое##чип")).font(.app(size: 14, weight: .medium)).lineLimit(1)
        }
        .foregroundStyle(Color.bloomInk)
        .padding(12)
        .frame(minWidth: 92, minHeight: 88, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(Color.bloomChevron, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        .contentShape(Rectangle())
    }

    /// Лента маленьких карточек категорий: значок, название, число и шеврон. Нажатие открывает экран категории.
    private var categoryRibbon: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(ribbonGroups) { g in
                    NavigationLink(value: R24Route.group(g.id)) { R24CategoryCard(group: g) }
                        .buttonStyle(.plain)
                        .disabled(selecting)
                        .accessibilityLabel(L("\(g.title), \(BloomFormat.products(g.products.count)). Открыть категорию"))
                        .modifier(CustomCategoryMenu(category: customCategories.first { "custom-" + $0.id == g.id && $0.insideZone },
                                                     edit: { zoneCategoryToEdit = $0 }, delete: deleteCustom))
                }
                if let key = openZoneKey {
                    Button {
                        if ProAccess.isPro { nestedCreation = NestedCreation(id: key) } else { showZonePro = true }
                    } label: { newNestedCard }
                        .buttonStyle(.plain)
                        .disabled(selecting)
                        .accessibilityLabel(ProAccess.isPro ? L("Новая категория в этой зоне") : L("Новая категория в этой зоне, функция Pro"))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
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
                    removable(Set(names).count == 1 ? names[0] : L("Бренды: \(brandKeys.count)")) { brandKeys = [] }
                }
                Button(L("Сбросить")) { withAnimation(.snappy) { filters = []; badgeIDs = []; brandKeys = []; sort = .stages } }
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
                Image(systemName: "xmark").accessibilityHidden(true).font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 12).frame(height: 30)
            .bloomSurface(Capsule())
            .overlay(Capsule().strokeBorder(Color.bloomInk.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Счётчик и плитка

    @ViewBuilder private var content: some View {
        let list = visible
        if list.isEmpty {
            if filters.isEmpty && badgeIDs.isEmpty && brandKeys.isEmpty && zone == nil {
                // Фильтров нет: раздел просто пуст (R14-4).
                HStack(spacing: 14) {
                    MoodOrb(mood: .evening, size: 48)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("Здесь пока пусто")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        Text(L("Добавьте первое средство кнопкой «+».")).font(.app(size: 14)).foregroundStyle(Color.bloomMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            } else {
                R24EmptyFilter { withAnimation(.snappy) { filters = []; badgeIDs = []; brandKeys = []; zone = nil } }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text(BloomFormat.products(list.count))
                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    .padding(.leading, 2)
                    .accessibilityIdentifier("shelf-count")
                items(list)
            }
        }
    }

    @ViewBuilder private func items(_ list: [Product]) -> some View {
        switch layout {
        case .grid:
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(list, id: \.uid) { p in
                    cell(p) {
                        ProductTile(product: p, badge: firstBadge(p), selecting: selecting, isSelected: selected.contains(p.uid))
                    }
                }
            }
        case .list:
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.uid) { i, p in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, selecting ? 98 : 66) }
                    cell(p) { R24ProductRow(product: p, selecting: selecting, isSelected: selected.contains(p.uid), badge: firstBadge(p)) }
                }
            }
            .padding(.horizontal, 12)
            .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    /// Один значок в строке: свой значок, затем «Обзор», затем «Подарок».
    private func firstBadge(_ p: Product) -> R24BadgeChip.Model? {
        if let b = badges.first(where: { p.customBadgeIDs.contains($0.id) }) {
            return .init(title: b.title, icon: b.systemImage, tint: BloomTint.stable(for: b.title))
        }
        if p.needsReview { return .init(title: L("Обзор"), icon: "video", tint: .aqua) }
        if p.isBrandGift { return .init(title: L("Подарок"), icon: "gift", tint: .lavender) }
        return nil
    }

    /// Нажатие — карточка (или отметка в режиме выбора); долгое нажатие — режим выбора.
    @ViewBuilder private func cell<C: View>(_ p: Product, @ViewBuilder label: () -> C) -> some View {
        // Одна кнопка на оба режима: когда палец отпускают после долгого нажатия, её действие срабатывает ещё раз.
        // Это нажатие гасим, иначе вместе с режимом выбора открывалась карточка (R14-2). Держать плитку могут и долго (R18-1).
        Button {
            if let hold = longPressed, hold.uid == p.uid, Date.now.timeIntervalSince(hold.at) < 10 {
                longPressed = nil
                return
            }
            longPressed = nil
            if selecting {
                if selected.contains(p.uid) { selected.remove(p.uid) } else { selected.insert(p.uid) }
                Haptics.selection()
            } else {
                path.append(.product(p.uid))
            }
        } label: { label() }
        .buttonStyle(.plain)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in
            guard !selecting else { return }
            longPressed = (p.uid, .now)
            Haptics.selection()
            withAnimation(.snappy) { selecting = true; selected = [p.uid] }
            TabBarVisibility.shared.hide()
        })
    }

    private var selectionBar: some View {
        HStack(spacing: 10) {
            // «Поездка» бесплатна, поэтому лист открыт всем; свои подборки внутри отмечены как Pro.
            Button { showAddToCollection = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.stack.3d.up").accessibilityHidden(true).font(.system(size: 15, weight: .semibold))
                    Text(L("В подборку")).font(.app(size: 17, weight: .semibold))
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
            .accessibilityLabel(L("Отметить сегодня"))
            // «Готово» в шапке уезжает при прокрутке, выход должен быть под рукой (R18-10).
            Button { endSelection() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 56, height: 56)
                    .bloomSurface(Circle())
                    .bloomCardShadow()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Закончить выбор"))
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}

// MARK: - Чип Pro

/// Чип «Pro»: днём лавандовый (цвет Pro в палитре 27.12), ночью прежний лаймовый.
struct R24ProChip: View {
    var body: some View {
        Text("Pro").font(.app(size: 11, weight: .bold))
            .foregroundStyle(Color(light: 0x16141C, dark: DarkTheme.limeTextHex))
            .padding(.horizontal, 8).frame(height: 22)
            .background(Color(light: 0xC9B6FF, dark: DarkTheme.limeHex), in: Capsule())
            .accessibilityLabel(L("Функция Pro"))
    }
}

// MARK: - Строка и плитка средства

/// Срок словами: тёмный чип, когда горит (≤7 дней; ночью лаймовый), вышел — красный текст, иначе серым.
struct R24ExpiryLabel: View {
    let product: Product
    var compact = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let days = product.daysUntilExpiry {
            let tone = product.expiryTone
            let text: String = {
                if days < 0 { return L("срок вышел") }
                if days == 0 { return L("последний день") }
                if days <= 30 { return L("ещё \(days) \(BloomFormat.days(days))") }
                if let d = product.effectiveExpiry { return L("до \(BloomFormat.untilShort(d))") }
                return ""
            }()
            // Срок вышел: плашка в обеих темах (решение 01.01).
            let filled = tone == .soon || tone == .expired
            Text(text)
                .font(.app(size: compact ? 11 : 12, weight: .semibold))
                .foregroundStyle(tone.foreground)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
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
        if product.isBrush {
            Text(product.tileStatus).font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
        } else if product.isUnopened {
            Text(L("новое, не вскрыто")).font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
        } else {
            HStack(spacing: 6) {
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.bloomLine)
                    Capsule().fill(Color.bloomInk.opacity(0.55))
                        .frame(width: width * CGFloat(product.remainingPercent) / 100)
                }
                .frame(width: width, height: 4)
                Text(L("осталось \(product.remainingPercent)%")).font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
                    .lineLimit(1).fixedSize()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Осталось \(product.remainingPercent) процентов"))
        }
    }
}

struct R24SelectMark: View {
    var isOn: Bool
    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 22, weight: .regular))
            .foregroundStyle(isOn ? Color.bloomInk : Color.bloomChevron)
            .accessibilityLabel(isOn ? L("Выбрано") : L("Не выбрано"))
    }
}

/// Компактная строка: вид «Список» на полке и выбор средств для подборки.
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
                        Image(systemName: "heart.fill").accessibilityLabel(L("В любимом")).font(.system(size: 9, weight: .bold)).foregroundStyle(Color.heartOn)
                            .frame(width: 18, height: 18).bloomSurface(Circle())
                            .offset(x: 4, y: 4)
                    }
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(product.displayName)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    // С кружком выбора места меньше: название переносится, а не обрезается (R19-9).
                    .lineLimit(selecting ? 3 : 1)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(product.brand.isEmpty ? product.typeTitle : product.brand)
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                    if let badge { R24BadgeChip(model: badge) }
                }
                R24RemainingBar(product: product).padding(.top, 2)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 4) {
                R24ExpiryLabel(product: product)
                if product.rating > 0 { TileRatingMark(rating: product.rating) }
            }
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}

// MARK: - Карточка категории в ленте и экран категории

/// Маленькая карточка категории: значок цвета аква без подложки, название, число и шеврон.
struct R24CategoryCard: View {
    let group: R24Group

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TypeIcon(name: group.icon, size: 16).accessibilityHidden(true)
                .foregroundStyle(Color.bloomAquaInk)
                .frame(height: 20, alignment: .leading)
            Text(group.title)
                .font(.app(size: 14, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(1)
                .padding(.top, 10)
            HStack(spacing: 4) {
                Text("\(group.products.count)").font(.app(size: 12))
                Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 8, weight: .bold))
            }
            .foregroundStyle(Color.bloomMuted)
            .padding(.top, 2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(minWidth: 104, alignment: .leading)
        .bloomSurface(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .bloomCardShadow()
        .contentShape(Rectangle())
    }
}

/// Меню долгого нажатия у своей категории; у встроенных его нет.
private struct CustomCategoryMenu: ViewModifier {
    let category: CustomCategory?
    let edit: (CustomCategory) -> Void
    let delete: (CustomCategory) -> Void

    func body(content: Content) -> some View {
        if let category {
            content.contextMenu {
                Button(L("Изменить"), systemImage: "pencil") { edit(category) }
                Button(L("Удалить"), systemImage: "trash", role: .destructive) { delete(category) }
            }
        } else {
            content
        }
    }
}

/// Экран категории: только здесь средства одной категории стоят отдельным списком.
struct R24CategoryView: View {
    let groupID: String
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Query private var customCategories: [CustomCategory]
    @Query(sort: \CustomBadge.createdAt) private var badges: [CustomBadge]
    @State private var sort: ShelfSort = .expiry
    @State private var showsAdd = false
    @State private var showsPro = false

    private var group: R24Group? {
        R24Stage.groups(products.filter(\.isOnShelf), custom: customCategories).first { $0.id == groupID }
    }

    /// Название пустой категории: у встроенной известно по ключу, у своей по записи.
    private var fallbackTitle: String {
        if let c = customCategories.first(where: { "custom-" + $0.id == groupID }) { return c.title }
        if let c = ProductCategory(rawValue: groupID) { return c.title }
        return L("Другое")
    }

    var body: some View {
        let group = group
        let items = group?.products ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    ShelfBackButton()
                    Spacer()
                    if items.count > 1 { ShelfSortMenu(sort: $sort) }
                }
                .padding(.top, 4)

                Text(group?.title ?? fallbackTitle)
                    .font(.display(size: 34))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 14)
                Text(subtitle(section: group?.section ?? "", count: items.count))
                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    .padding(.top, 4)
                    .accessibilityIdentifier("category-subtitle")

                if items.isEmpty {
                    Text(L("В этой категории сейчас нет средств на полке"))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .padding(.top, 14)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(sort.apply(to: items), id: \.uid) { p in
                            NavigationLink(value: R24Route.product(p.uid)) { ProductTile(product: p, badge: badge(p)) }
                                .buttonStyle(.plain)
                                .productContextMenu(p)
                        }
                    }
                    .padding(.top, 14)
                }
                addButton.padding(.top, 18)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, BloomInsets.tabBar)
        }
        .scrollIndicators(.hidden)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsAdd) { NavigationStack { addForm } }
        .sheet(isPresented: $showsPro) { ProInfoView() }
    }

    /// Без Pro в типе уже 5 средств: добавить сюда нельзя.
    private var isFull: Bool {
        let key: String
        if groupID.hasPrefix("custom-") {
            key = Lifecycle.limitKey(category: nil, customCategoryID: String(groupID.dropFirst("custom-".count)))
        } else if let category = ProductCategory(rawValue: groupID), category != .other {
            key = Lifecycle.limitKey(category: category, customCategoryID: "")
        } else {
            // «Другое» собрано из разных зон, у каждой свои 5 мест: заполненную зону покажет сама форма.
            return false
        }
        return Lifecycle.fullKeys(products).contains(key)
    }

    @ViewBuilder private var addButton: some View {
        VStack(spacing: 4) {
            Button(L("Добавить средство")) { showsAdd = true }
                .buttonStyle(BloomPrimaryButtonStyle())
                .disabled(isFull)
                .accessibilityIdentifier("category-add")
            if isFull {
                Text(L("Здесь уже \(Lifecycle.freeLimit) средств, это максимум без Pro"))
                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
                Button { showsPro = true } label: {
                    Text(L("Подробнее о Pro")).font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Форма сразу с типом этой категории. У «Другого» тип человек выбирает сам, открыт нужный раздел.
    private var addForm: AddProductView {
        if groupID.hasPrefix("custom-") {
            return AddProductView(prefilledCustomCategoryID: String(groupID.dropFirst("custom-".count)))
        }
        if let category = ProductCategory(rawValue: groupID), category != .other {
            return AddProductView(prefilledCategory: category)
        }
        return AddProductView(prefilledSection: TaxonomyCatalog.section(id: groupID.hasSuffix("makeup") ? "makeup-face" : "care-face"))
    }

    private func subtitle(section: String, count: Int) -> String {
        section.isEmpty ? BloomFormat.products(count) : "\(section) · \(BloomFormat.products(count))"
    }

    private func badge(_ p: Product) -> R24BadgeChip.Model? {
        if let b = badges.first(where: { p.customBadgeIDs.contains($0.id) }) {
            return .init(title: b.title, icon: b.systemImage, tint: BloomTint.stable(for: b.title))
        }
        if p.needsReview { return .init(title: L("Обзор"), icon: "video", tint: .aqua) }
        if p.isBrandGift { return .init(title: L("Подарок"), icon: "gift", tint: .lavender) }
        return nil
    }
}

// MARK: - Пустые состояния со Спуном

struct R24EmptyShelf: View {
    var add: () -> Void = {}
    var body: some View {
        VStack(spacing: 14) {
            MoodOrb(mood: .day, size: 72)
            Text(L("Полка пока пуста")).font(.app(size: 20, weight: .semibold)).foregroundStyle(Color.bloomInk)
            Text(L("Начните с названия, остальное Спун подскажет. Срок годности, остаток и подборки появятся здесь."))
                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: add) {
                Text(L("Добавить первое средство")).font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomOnAction)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.bloomAction, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            VStack(alignment: .leading, spacing: 10) {
                hint("drop", L("Уход и косметичка в одном списке"))
                hint("calendar", L("Напомним, когда срок подходит к концу"))
                hint("square.stack.3d.up", L("Подборки под поездку или образ"))
            }
            .padding(.top, 10)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .bloomSurface(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func hint(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).accessibilityHidden(true).font(.system(size: 14, weight: .medium)).foregroundStyle(Color.bloomMuted).frame(width: 22)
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
                Text(L("Ничего не нашлось")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text(L("С такими фильтрами пусто. Спун поискал везде.")).font(.app(size: 14)).foregroundStyle(Color.bloomMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L("Сбросить фильтры"), action: reset)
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
                    title(L("Вид"))
                    BloomSegmented(options: [(R24Layout.grid, L("Плитка")), (.list, L("Список"))], selection: $layout)

                    title(L("Сортировка"))
                    VStack(spacing: 0) {
                        ForEach(R24Sort.allCases, id: \.self) { s in
                            if s != .stages { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                            Button { sort = s } label: {
                                HStack {
                                    Text(s.title).font(.app(size: 16)).foregroundStyle(Color.bloomInk)
                                    Spacer()
                                    if sort == s { Image(systemName: "checkmark").accessibilityLabel(L("Выбрано")).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk) }
                                }
                                .frame(height: 48).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    title(L("Показать"))
                    R24Flow(spacing: 8) {
                        ForEach([R24Filter.soon, .opened, .new], id: \.self) { f in
                            BloomChip(title: f.title, isOn: filters.contains(f)) {
                                if filters.contains(f) { filters.remove(f) } else { filters.insert(f) }
                            }
                        }
                    }

                    // Значки на полке живут только здесь, в фильтре.
                    title(L("Значки"))
                    R24Flow(spacing: 8) {
                        ForEach([R24Filter.gift, .review], id: \.self) { f in
                            badgeChip(f == .gift ? "gift" : "video", f.title, f == .gift ? .lavender : .aqua, filters.contains(f)) {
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
                                Image(systemName: "plus").accessibilityHidden(true).font(.system(size: 12, weight: .semibold))
                                Text(L("Свой значок")).font(.app(size: 14, weight: .medium))
                            }
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 14).frame(height: 38)
                            .overlay(Capsule().strokeBorder(Color.bloomMuted.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                        }
                        .buttonStyle(.plain)
                    }

                    title(L("Бренд"))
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
                                    Image(systemName: brandKeys.contains(b.key) ? "checkmark.circle.fill" : "circle").accessibilityLabel(brandKeys.contains(b.key) ? L("Выбрано") : L("Не выбрано"))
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
                                    Text(L("Все бренды · \(brands.count)")).font(.app(size: 15, weight: .medium)).foregroundStyle(Color.bloomInk)
                                    Spacer()
                                    Image(systemName: "chevron.down").accessibilityHidden(true).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                                }
                                .frame(height: 46).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    title(L("Ещё"))
                    VStack(spacing: 0) {
                        moreRow(L("Свои разделы"), nil, action: openSections)
                        Rectangle().fill(Color.bloomLine).frame(height: 1)
                        moreRow(L("Архив"), archivedCount > 0 ? "\(archivedCount)" : nil, action: openArchive)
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
                    Text(L("Показать \(BloomFormat.products(resultCount()))")).font(.app(size: 17, weight: .semibold))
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
                    Text(L("Сортировка и фильтры")).font(.app(size: 17, weight: .semibold))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L("Сбросить")) { filters = []; badgeIDs = []; brandKeys = []; sort = .stages }
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func badgeChip(_ icon: String, _ text: String, _ tint: BloomTint, _ on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).accessibilityHidden(true).font(.system(size: 12, weight: .semibold))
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
                Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.bloomChevron)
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
            Image(systemName: model.icon).accessibilityHidden(true).font(.system(size: 9, weight: .semibold))
            Text(model.title).font(.app(size: 11, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(model.tint.ink)
        .padding(.horizontal, 7).frame(height: 20)
        .background(model.tint.soft, in: Capsule())
    }
}
