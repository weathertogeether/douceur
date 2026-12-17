import SwiftUI
import SwiftData

// MARK: - Полка: три крупные карточки с провалом внутрь

/// Куда можно провалиться с полки.
enum ShelfRoute: Hashable {
    case group(BeautyGroup)
    case travel
    case all
    case archive
    case mine
    /// Закончившиеся — «Обновить».
    case refill
    /// Встроенный раздел по id («care-face», «makeup-lips»).
    case section(String)
}

struct ShelfView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Query(sort: \CustomSection.createdAt) private var customSections: [CustomSection]
    @Query private var customCategories: [CustomCategory]
    @State private var path: [ShelfRoute] = []
    @State private var showSearch = false
    @State private var showNotifications = false
    @State private var newSectionTitle = ""
    @State private var showNewSection = false
    @State private var didApplyLaunchRoute = false
    @State private var showTravelPicker = false

    /// На полке — всё, что не в архиве.
    private var shelf: [Product] { products.filter { $0.state.isActive } }
    private var archived: [Product] { products.filter { $0.state.isArchived } }
    private var refill: [Product] { Product.refillSorted(products) }
    private var travel: [Product] { shelf.filter(\.isTravel) }
    private func groupProducts(_ group: BeautyGroup) -> [Product] {
        group.areas.flatMap { area -> [Product] in
            let section = ShelfSection(group: group, area: area)
            return shelf.filter { CustomTaxonomy.product($0, belongsTo: section.id, builtIn: section, categories: customCategories) }
        }
    }

    /// Всё, что не попало в «Уход» и «Косметичку»: свои разделы и «Другое». Вместе с ними счётчики сходятся.
    private var restCount: Int {
        shelf.count - groupProducts(.care).count - groupProducts(.makeup).count
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                BloomBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .center) {
                            Text("Полка")
                                .font(.app(size: 34, weight: .medium))
                                .foregroundStyle(Color.bloomInk)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            moreMenu
                        }
                        .padding(.top, 8)

                        searchRow.padding(.top, 20)

                        bento.padding(.top, 24)

                        if travel.isEmpty {
                            // Пустую белую плитку «В поездку» не рисуем — только тихая ссылка.
                            Button { showTravelPicker = true } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "suitcase").font(.system(size: 14, weight: .medium))
                                    Text("Отметить средства для поездки").font(.app(size: 15))
                                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                                }
                                .foregroundStyle(Color.bloomMuted)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 8)
                        }

                        if !refill.isEmpty {
                            NavigationLink(value: ShelfRoute.refill) {
                                ShelfQuietRow(title: "Обновить", trailing: BloomFormat.products(refill.count))
                                    .padding(.horizontal, 16)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                    .bloomCardShadow()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Обновить: закончились \(BloomFormat.products(refill.count))")
                            .padding(.top, travel.isEmpty ? 4 : 12)
                        }

                        if restCount > 0 {
                            NavigationLink(value: ShelfRoute.mine) {
                                ShelfQuietRow(title: "Свои разделы и другое", trailing: BloomFormat.products(restCount))
                                    .padding(.horizontal, 16)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                    .bloomCardShadow()
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 12)
                        }

                        NavigationLink(value: ShelfRoute.all) {
                            HStack(spacing: 6) {
                                Text("Все средства").foregroundStyle(Color.bloomInk)
                                Text("· \(shelf.count)").foregroundStyle(Color.bloomMuted)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color.bloomMuted)
                            }
                            .font(.app(size: 15))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Все средства, \(BloomFormat.products(shelf.count))")
                        .padding(.top, 16)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, BloomInsets.tabBar)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ShelfRoute.self) { route in
                switch route {
                case .group(let group):
                    ShelfGroupView(group: group)
                case .section(let id):
                    if let section = TaxonomyCatalog.section(id: id) {
                        ShelfSectionView(title: section.title, sectionKey: section.id, builtIn: section)
                    }
                case .travel:
                    ProductListView(title: "В поездку", products: travel,
                                    emptyTitle: "В поездку пока ничего",
                                    emptyMessage: "Включите «Беру в поездки» в карточке средства — оно появится здесь",
                                    showsOrbWhenEmpty: true, prefillTravel: true)
                case .all:
                    ProductListView(title: "Все средства", products: shelf,
                                    emptyTitle: "Полка пустая", emptyMessage: "",
                                    showsTestingFilter: true, refillProducts: refill)
                case .archive:
                    ProductListView(title: "Архив", products: archived, emptyTitle: "Архив пуст", emptyMessage: "")
                case .mine:
                    ShelfCustomSectionsView()
                case .refill:
                    RefillListView()
                }
            }
            .sheet(isPresented: $showSearch) {
                NavigationStack { ProductSearchView() }
            }
            .sheet(isPresented: $showNotifications) {
                NotificationsView()
            }
            .sheet(isPresented: $showTravelPicker) {
                TravelPickSheet()
            }
            .newSectionAlert(isPresented: $showNewSection, title: $newSectionTitle) { title in
                modelContext.insert(CustomSection(title: title))
                try? modelContext.save()
            }
            .onAppear(perform: applyLaunchRoute)
        }
    }

    /// Для проверки в симуляторе: `-shelf-open care|makeup|travel|all|mine|archive`.
    private func applyLaunchRoute() {
        guard !didApplyLaunchRoute else { return }
        didApplyLaunchRoute = true
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-shelf-open"), i + 1 < args.count else { return }
        let value = args[i + 1]
        if value.hasPrefix("care-") || value.hasPrefix("makeup-") {
            // `-shelf-open care-face` — сразу раздел, с группой под ним в стеке.
            let group: BeautyGroup = value.hasPrefix("care-") ? .care : .makeup
            path = [.group(group), .section(value)]
            return
        }
        let route: ShelfRoute? = switch value {
        case "care": .group(.care)
        case "makeup": .group(.makeup)
        case "travel": .travel
        case "all": .all
        case "mine": .mine
        case "archive": .archive
        case "refill": .refill
        default: nil
        }
        if let route { path = [route] }
    }

    // MARK: Бенто

    private var bento: some View {
        let care = groupProducts(.care), makeup = groupProducts(.makeup)
        return HStack(alignment: .top, spacing: 12) {
            NavigationLink(value: ShelfRoute.group(.care)) {
                ShelfCareTile(products: care)
            }
            VStack(spacing: 12) {
                NavigationLink(value: ShelfRoute.group(.makeup)) {
                    ShelfSmallTile(title: "Косметичка", products: makeup, shader: .cool)
                }
                if !travel.isEmpty {
                    NavigationLink(value: ShelfRoute.travel) {
                        ShelfSmallTile(title: "В поездку", products: travel, shader: .lilac, showsCount: true)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .frame(height: travel.isEmpty ? 300 : 428)
    }

    // MARK: Поиск и меню

    private var searchRow: some View {
        Button { showSearch = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
                Text("Найти средство")
                    .font(.app(size: 15))
                    .foregroundStyle(Color.bloomMuted)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(Color.white, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Поиск по полке")
    }

    private var moreMenu: some View {
        Menu {
            Button("Мои разделы", systemImage: "folder") { path.append(.mine) }
            Button(archived.isEmpty ? "Архив" : "Архив · \(archived.count)", systemImage: "archivebox") { path.append(.archive) }
            Divider()
            Button("Новый раздел · Pro", systemImage: "folder.badge.plus") {
                newSectionTitle = ""
                showNewSection = true
            }
            Button("Напоминания о сроках", systemImage: "bell") { showNotifications = true }
        } label: {
            RoundIconLabel(systemName: "ellipsis")
        }
        .accessibilityLabel("Ещё: мои разделы, архив, новый раздел")
    }

}

/// Высокая плитка «Уход»: тёплая аура, чип срочного, точечная цифра количества.
struct ShelfCareTile: View {
    var products: [Product]

    var body: some View {
        ShaderTile(shader: .tall, radius: 30, padding: 0, neon: true) {
            VStack(alignment: .leading, spacing: 0) {
                ShelfUrgencyBadge(products: products, compact: true)
                Spacer(minLength: 8)
                if products.isEmpty {
                    Text("Пусто").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                } else {
                    DotNumber(text: "\(products.count)", size: products.count > 99 ? 44 : 70)
                    Text(BloomFormat.plural(products.count, "средство", "средства", "средств"))
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomAuraText)
                        .padding(.top, 8)
                }
                Text("Уход")
                    .font(.app(size: 17, weight: .semibold))
                    .padding(.top, 14)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .frame(maxHeight: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Уход, \(products.isEmpty ? "пусто" : BloomFormat.products(products.count))")
    }
}

/// Правая плитка бенто: «Косметичка» (холодная аура) или «В поездку» (сиреневая аура r6, с точечной цифрой).
/// Пустую «В поездку» не показываем вовсе — на полке вместо неё тихая ссылка.
struct ShelfSmallTile: View {
    var title: String
    var products: [Product]
    var shader: BloomShader = .cool
    var showsCount = false

    var body: some View {
        ShaderTile(shader: shader, radius: 30, padding: 0) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .top) {
                    ShelfUrgencyBadge(products: products, compact: true)
                    Spacer()
                }
                Spacer(minLength: 4)
                if showsCount, !products.isEmpty {
                    DotNumber(text: "\(products.count)", size: 40)
                        .padding(.bottom, 8)
                }
                Text(title)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1).minimumScaleFactor(0.85)
                Text(products.isEmpty ? "Пусто" : BloomFormat.products(products.count))
                    .font(.app(size: 15))
                    .foregroundStyle(shader == .cool ? Color(hex: 0x2E3B33) : Color.bloomAuraText)
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .frame(maxHeight: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(products.isEmpty ? "пусто" : BloomFormat.products(products.count))")
    }
}

/// Тихая строка без иконки: название и число справа.
struct ShelfQuietRow: View {
    var title: String
    var trailing: String?
    var showsPro = false
    var systemImage = "chevron.right"

    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
            if showsPro { ProTag() }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
            }
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.bloomChevron)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// Истекшие — «N разобрать», иначе ближайший срок, если он в пределах месяца. Иначе ничего.
struct ShelfUrgencyBadge: View {
    var products: [Product]
    /// На плитках полки — только срочное (≤7 дней) и вышедшее.
    var compact = false
    var body: some View {
        let expired = products.filter { ($0.daysUntilExpiry ?? 0) < 0 }.count
        let nearest = products.compactMap(\.daysUntilExpiry).filter { $0 >= 0 }.min()
        if compact, expired == 0, (nearest ?? 99) > 7 {
            EmptyView()
        } else if expired > 0 {
            ExpiryChip(tone: .expired, text: "срок вышел · \(expired)")
                .accessibilityLabel("У \(BloomFormat.products(expired)) вышел срок")
        } else if let nearest, nearest <= 30 {
            ExpiryChip(tone: ExpiryTone(days: nearest),
                       text: nearest == 0 ? "срок сегодня" : (compact ? "срок · \(nearest) дн" : "ближайший срок · \(nearest) дн"))
                .accessibilityLabel("Ближайший срок через \(nearest) \(BloomFormat.days(nearest))")
        }
    }
}

extension View {
    /// Алерт «Новый раздел» — общий для полки и «Моих разделов».
    func newSectionAlert(isPresented: Binding<Bool>, title: Binding<String>, onCreate: @escaping (String) -> Void) -> some View {
        alert("Новый раздел", isPresented: isPresented) {
            TextField("Название", text: title)
            Button("Создать") {
                let clean = CustomTaxonomy.clean(title.wrappedValue)
                guard !clean.isEmpty else { return }
                onCreate(clean)
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Например, «Парфюмерия» или «Для дома»")
        }
    }
}

// MARK: - Группа: Уход / Косметичка → Лицо, Волосы, Тело

struct ShelfGroupView: View {
    let group: BeautyGroup

    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Query private var customCategories: [CustomCategory]

    private var title: String { group == .makeup ? "Косметичка" : "Уход" }

    private func items(_ section: ShelfSection) -> [Product] {
        products.filter {
            $0.isOnShelf && CustomTaxonomy.product($0, belongsTo: section.id, builtIn: section, categories: customCategories)
        }
    }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { ShelfBackButton(); Spacer() }.padding(.top, 4)
                    BloomTitle(title: title).padding(.top, 14)

                    ShelfCard {
                        let sections = group.areas.map { ShelfSection(group: group, area: $0) }
                        ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                            let list = items(section)
                            NavigationLink(value: ShelfRoute.section(section.id)) {
                                ZoneRow(section: section, products: list)
                            }
                            .buttonStyle(.plain)
                            if index < sections.count - 1 { ShelfDivider() }
                        }
                    }
                    .padding(.top, 18)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Строка зоны: значок на цвете зоны, название, сколько средств и ближайший срок.
struct ZoneRow: View {
    let section: ShelfSection
    let products: [Product]

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: section.systemImage)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(ZoneTint.ink)
                .frame(width: 40, height: 40)
                .background(ZoneTint.background(group: section.group, area: section.area), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(section.shortTitle).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text(products.isEmpty ? "Пусто" : BloomFormat.products(products.count))
                    .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
            }
            Spacer(minLength: 8)
            ShelfUrgencyBadge(products: products)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - Мои разделы

struct ShelfCustomSectionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Query(sort: \CustomSection.createdAt) private var customSections: [CustomSection]
    @Query private var customCategories: [CustomCategory]
    @State private var newSectionTitle = ""
    @State private var showNewSection = false
    @State private var sectionToDelete: CustomSection?

    private var shelf: [Product] { products.filter { $0.state.isActive } }
    private var otherProducts: [Product] {
        shelf.filter { $0.customCategoryID.isEmpty && $0.category.group == .other }
    }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { ShelfBackButton(); Spacer() }.padding(.top, 4)
                    BloomTitle(title: "Мои разделы").padding(.top, 14)

                    ShelfCard {
                        ForEach(customSections) { custom in
                            let list = shelf.filter {
                                CustomTaxonomy.product($0, belongsTo: custom.id, builtIn: nil, categories: customCategories)
                            }
                            NavigationLink(destination: ShelfSectionView(title: custom.title, sectionKey: custom.id, builtIn: nil)) {
                                BloomRow(icon: custom.symbol, tint: BloomTint.stable(for: custom.title), title: custom.title,
                                         subtitle: list.isEmpty ? "Пусто" : BloomFormat.products(list.count)) {
                                    ShelfUrgencyBadge(products: list)
                                }
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Удалить раздел", systemImage: "trash", role: .destructive) { sectionToDelete = custom }
                            }
                            ShelfDivider()
                        }

                        if !otherProducts.isEmpty {
                            NavigationLink(destination: ProductListView(title: "Другое", products: otherProducts)) {
                                BloomRow(icon: "square.grid.2x2", tint: .lavender, title: "Другое",
                                         subtitle: BloomFormat.products(otherProducts.count)) {
                                    ShelfUrgencyBadge(products: otherProducts)
                                }
                            }
                            .buttonStyle(.plain)
                            ShelfDivider()
                        }

                        Button {
                            newSectionTitle = ""
                            showNewSection = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "plus")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.bloomInk)
                                    .frame(width: 40, height: 40)
                                    .background(Color.bloomCanvas, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                                Text("Новый раздел").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                ProTag()
                                Spacer()
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Новый раздел")
                    }
                    .padding(.top, 18)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .newSectionAlert(isPresented: $showNewSection, title: $newSectionTitle) { title in
            modelContext.insert(CustomSection(title: title))
            try? modelContext.save()
        }
        .confirmationDialog(
            "Удалить раздел?",
            isPresented: Binding(get: { sectionToDelete != nil }, set: { if !$0 { sectionToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Удалить раздел", role: .destructive) {
                if let section = sectionToDelete {
                    CustomTaxonomy.delete(section: section, categories: customCategories, products: products, context: modelContext)
                }
                sectionToDelete = nil
            }
        } message: {
            Text("Средства останутся на полке: в разделе по своему типу, а без типа — в «Другом».")
        }
    }
}

/// Круглая кнопка «Назад». Читает dismiss сама, чтобы экран-родитель не перерисовывался по кругу;
/// на корневом экране вкладки не показывается.
struct ShelfBackButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        // Все экраны с этой кнопкой открываются поверх (push), поэтому кнопка видна всегда.
        RoundIconButton(systemName: "chevron.left", label: "Назад") { dismiss() }
    }
}

/// Белая карточка-список с внутренним отступом 14.
struct ShelfCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, 14)
            .padding(.vertical, 2)
            .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
    }
}

struct ShelfDivider: View {
    var body: some View {
        Rectangle().fill(Color(hex: 0xEFEDF3)).frame(height: 1)
    }
}

// MARK: - Раздел (макет 03-Section2)

struct ShelfSectionView: View {
    let title: String
    let sectionKey: String
    let builtIn: ShelfSection?

    private enum Filter: Hashable { case all, builtIn(ProductCategory), custom(String) }

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]
    @State private var filter: Filter = .all
    @State private var sort: ShelfSort = .expiry
    @State private var showsAdd = false
    @State private var newCategoryTitle = ""
    @State private var showNewCategory = false
    @State private var categoryToDelete: CustomCategory?

    private var sectionCustomCategories: [CustomCategory] {
        customCategories.filter { $0.sectionKey == sectionKey }
    }

    private var sectionProducts: [Product] {
        products.filter {
            $0.state.isActive && CustomTaxonomy.product($0, belongsTo: sectionKey, builtIn: builtIn, categories: customCategories)
        }
    }

    private func products(for filter: Filter) -> [Product] {
        switch filter {
        case .all: sectionProducts
        case .builtIn(let category): sectionProducts.filter { $0.customCategoryID.isEmpty && $0.category == category }
        case .custom(let id): sectionProducts.filter { $0.customCategoryID == id }
        }
    }

    private var selectedCategory: ProductCategory? {
        if case .builtIn(let category) = filter { return category }
        return nil
    }

    private var selectedCustomID: String {
        if case .custom(let id) = filter { return id }
        return ""
    }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    topBar.padding(.top, 4)

                    BloomTitle(title: title)
                        .padding(.top, 14)

                    chips.padding(.top, 14)

                    if let category = selectedCategory {
                        NavigationLink(destination: RatingsView(category: category)) {
                            ShelfCard {
                                BloomRow(icon: "chart.bar", tint: .lime, title: "Лучшие средства") { EmptyView() }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Лучшие средства")
                        .padding(.top, 14)
                    }

                    ShelfProductGrid(products: sort.apply(to: products(for: filter)),
                                     emptyTitle: "Здесь пока пусто",
                                     emptyMessage: "Добавьте первое средство в этот раздел",
                                     showsOrb: true,
                                     onAdd: { showsAdd = true })
                        .padding(.top, 14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsAdd) {
            NavigationStack {
                // Встроенный раздел: только зона, тип выбирает человек (BUG-07).
                // Свой раздел: средство попадает в него только через подкатегорию — берём выбранную или первую (BUG-06).
                AddProductView(prefilledCategory: selectedCategory,
                               prefilledCustomCategoryID: selectedCustomID.isEmpty && builtIn == nil
                                   ? (sectionCustomCategories.first?.id ?? "") : selectedCustomID,
                               prefilledSection: builtIn)
            }
        }
        .alert("Новая подкатегория", isPresented: $showNewCategory) {
            TextField("Название", text: $newCategoryTitle)
            Button("Создать") {
                let name = CustomTaxonomy.clean(newCategoryTitle)
                guard !name.isEmpty else { return }
                modelContext.insert(CustomCategory(title: name, sectionKey: sectionKey))
                try? modelContext.save()
            }
            Button("Отмена", role: .cancel) {}
        }
        .confirmationDialog(
            "Удалить подкатегорию?",
            isPresented: Binding(get: { categoryToDelete != nil }, set: { if !$0 { categoryToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Удалить подкатегорию", role: .destructive) {
                if let category = categoryToDelete {
                    if filter == .custom(category.id) { filter = .all }
                    CustomTaxonomy.delete(category: category, products: products, context: modelContext)
                }
                categoryToDelete = nil
            }
        } message: {
            Text("Средства останутся на полке: в разделе по своему типу, а без типа — в «Другом».")
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            ShelfBackButton()
            Spacer()
            ShelfSortMenu(sort: $sort)
            RoundIconButton(systemName: "plus", label: "Добавить продукт") { showsAdd = true }
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                BloomChip(title: "Все \(sectionProducts.count)", isOn: filter == .all) { filter = .all }
                ForEach(builtIn?.categories ?? []) { category in
                    let count = products(for: .builtIn(category)).count
                    if count > 0 {
                        BloomChip(title: "\(category.title) \(count)", isOn: filter == .builtIn(category)) {
                            filter = .builtIn(category)
                        }
                    }
                }
                ForEach(sectionCustomCategories) { custom in
                    BloomChip(title: "\(custom.title) \(products(for: .custom(custom.id)).count)",
                              isOn: filter == .custom(custom.id)) { filter = .custom(custom.id) }
                        .contextMenu {
                            Button("Удалить подкатегорию", systemImage: "trash", role: .destructive) {
                                categoryToDelete = custom
                            }
                        }
                }
                Button {
                    newCategoryTitle = ""
                    showNewCategory = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .bold))
                        Text("Подкатегория").font(.app(size: 13, weight: .semibold))
                        ProTag()
                    }
                    .foregroundStyle(Color.bloomInk)
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .overlay(Capsule().stroke(Color.bloomLine, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    .frame(minHeight: 44)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Новая подкатегория")
            }
            .padding(.horizontal, 24)
        }
        .padding(.horizontal, -24)
    }
}

// MARK: - Сортировка

enum ShelfSort: String, CaseIterable {
    case expiry, newest, name

    var title: String {
        switch self {
        case .expiry: "По сроку"
        case .newest: "Сначала новые"
        case .name: "По названию"
        }
    }

    func apply(to list: [Product]) -> [Product] {
        switch self {
        case .expiry:
            list.sorted { ($0.daysUntilExpiry ?? .max, $1.createdAt) < ($1.daysUntilExpiry ?? .max, $0.createdAt) }
        case .newest:
            list.sorted { $0.createdAt > $1.createdAt }
        case .name:
            list.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        }
    }
}

struct ShelfSortMenu: View {
    @Binding var sort: ShelfSort
    var body: some View {
        Menu {
            Picker("Сортировка", selection: $sort) {
                ForEach(ShelfSort.allCases, id: \.self) { Text($0.title).tag($0) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.arrow.down").font(.system(size: 13, weight: .semibold))
                Text(sort.title).font(.app(size: 13, weight: .bold))
            }
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(Color.white, in: Capsule())
        }
        .accessibilityLabel("Сортировка: \(sort.title)")
    }
}

// MARK: - Общие элементы списков средств

struct ProTag: View {
    var body: some View {
        Text("Pro")
            .font(.app(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.bloomInk, in: Capsule())
            .accessibilityLabel("Функция Pro")
    }
}

struct ProductRow: View {
    let product: Product

    private var rowMarks: [(String, Color)] {
        var result: [(String, Color)] = []
        // Монохром: без розового и фиолетового.
        if product.isFavorite { result.append(("heart.fill", Color.heartOn)) }
        if product.isNew { result.append(("sparkle", Color.bloomMuted)) }
        if product.isBrandGift { result.append(("gift", Color.bloomMuted)) }
        if product.needsReview { result.append(("video", Color.bloomMuted)) }
        if product.isOpened { result.append(("seal", Color.bloomMuted)) }
        return result
    }

    private var rowMarkLabels: [String] {
        var result: [String] = []
        if product.isFavorite { result.append("Любимое") }
        if product.isNew { result.append("Новое") }
        if product.isBrandGift { result.append("Подарок от бренда") }
        if product.needsReview { result.append("Сделать обзор") }
        if product.isOpened { result.append("Вскрыто") }
        return result
    }

    var body: some View {
        HStack(spacing: 12) {
            ProductThumb(product: product, size: CGSize(width: 54, height: 54), radius: 14)
            VStack(alignment: .leading, spacing: 3) {
                Text(product.displayName)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if product.supportsShade, !product.shadeHex.isEmpty {
                        ShadeSwatch(hex: product.shadeHex, size: 12)
                    }
                    Text(product.brand.isEmpty ? (product.hasCategory ? product.category.title : "Без категории") : product.brand)
                        .font(.app(size: 15))
                        .foregroundStyle(Color.bloomMuted)
                        .lineLimit(1)
                }
                if product.state.isActive, let days = product.daysUntilExpiry, days <= 30 {
                    ExpiryChip(tone: product.expiryTone, text: product.expiryChipText)
                        .padding(.top, 3)
                } else {
                    Label(product.state.title, systemImage: product.state.systemImage)
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                }
            }
            Spacer(minLength: 4)
            VStack(spacing: 6) {
                let marks = rowMarks
                ForEach(Array(marks.prefix(3).enumerated()), id: \.offset) { _, mark in
                    Image(systemName: mark.0).foregroundStyle(mark.1)
                }
                if marks.count > 3 {
                    Text("+\(marks.count - 3)")
                        .font(.app(size: 11, weight: .semibold))
                        .foregroundStyle(Color.bloomMuted)
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 24)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(rowMarkLabels.joined(separator: ", "))
        }
    }
}

struct ProductPhotoView: View {
    let photoData: Data?
    var size: CGFloat = 44
    var cornerRadius: CGFloat = 12
    var initial: String = ""
    var category: ProductCategory? = nil

    var body: some View {
        if let photoData, let uiImage = UIImage(data: photoData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            let tint = BloomTint.stable(for: initial)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(tint.soft)
                .frame(width: size, height: size)
                .overlay {
                    ProductGlyph(kind: GlyphKind(category: category), size: size * 0.92, seed: initial)
                }
        }
    }
}
