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
    @MainActor private static var launchRouteApplied = false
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
                            HStack(spacing: 10) {
                                moreMenu
                                ProfileHeaderButton()
                            }
                        }
                        .padding(.top, 8)

                        // Поиск: строка вверху полки, уезжает с прокруткой, открывает полноэкранный поиск.
                        searchRow.padding(.top, 20)

                        bento.padding(.top, 24)

                        if !refill.isEmpty {
                            NavigationLink(value: ShelfRoute.refill) {
                                ShelfQuietRow(title: "Пора обновить", trailing: BloomFormat.products(refill.count))
                                    .padding(.horizontal, 16)
                                    .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                    .bloomCardShadow()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Пора обновить: закончились \(BloomFormat.products(refill.count))")
                            .padding(.top, 12)
                        }

                        if restCount > 0 {
                            NavigationLink(value: ShelfRoute.mine) {
                                ShelfQuietRow(title: "Свои разделы и другое", trailing: BloomFormat.products(restCount))
                                    .padding(.horizontal, 16)
                                    .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                    .bloomCardShadow()
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 12)
                        }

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
            .fullScreenCover(isPresented: $showSearch) {
                NavigationStack { SearchScreen() }
            }
            .onAppear {
                // Только для снимков: `-open-search` — сразу открыть поиск.
                if ProcessInfo.processInfo.arguments.contains("-open-search") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showSearch = true }
                }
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
        // Один раз за запуск: полка пересоздаётся при нажатии на вкладку, маршрут не должен открываться снова.
        guard !didApplyLaunchRoute, !Self.launchRouteApplied else { return }
        didApplyLaunchRoute = true
        Self.launchRouteApplied = true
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
                // На месте прежней «В поездку» — голубая «Все средства» с общим числом (решение основательницы).
                NavigationLink(value: ShelfRoute.all) {
                    ShelfSmallTile(title: "Все средства", products: shelf, shader: .sky, showsUrgency: false)
                }
            }
        }
        .buttonStyle(.plain)
        .frame(height: 428)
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
            .background(Color.bloomCard, in: Capsule())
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
                // Цифра всегда, и при 0, и при 1.
                // Ревью r10: одна схема плиток — цифра, под ней название, без повтора «6 средств».
                DotNumber(text: "\(products.count)", size: products.count > 99 ? 44 : 70)
                Text("Уход")
                    .font(.app(size: 17, weight: .semibold))
                    .padding(.top, 12)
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

/// Правая плитка бенто «Косметичка» (холодная аура) с точечной цифрой — всегда, и при 0, и при 1.
struct ShelfSmallTile: View {
    var title: String
    var products: [Product]
    var shader: BloomShader = .cool
    var showsCount = false
    /// У «Все средства» чип срока не нужен: он уже есть на «Уходе» и «Косметичке».
    var showsUrgency = true

    var body: some View {
        ShaderTile(shader: shader, radius: 30, padding: 0) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .top) {
                    if showsUrgency { ShelfUrgencyBadge(products: products, compact: true) }
                    Spacer()
                }
                Spacer(minLength: 4)
                // Цифра на всех плитках, в том числе при одном средстве; пустая — только «Пусто».
                DotNumber(text: "\(products.count)", size: 40)
                    .padding(.bottom, 8)
                // При крупном шрифте (AX5) — в две строки, без обрезки «Все средст…».
                Text(title)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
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
                .accessibilityHidden(true)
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
                .accessibilityLabel(BloomFormat.expiredCount(expired))
        } else if let nearest, nearest <= 30 {
            ExpiryChip(tone: ExpiryTone(days: nearest),
                       text: nearest == 0 ? "срок сегодня" : (compact ? "срок · \(nearest) дн" : "ближайший срок · \(nearest) дн"))
                .accessibilityLabel(nearest == 0 ? "Ближайший срок сегодня" : "Ближайший срок через \(nearest) \(BloomFormat.days(nearest))")
        }
    }
}

extension View {
    /// Алерт «Новый раздел» — общий для полки и «Моих разделов».
    /// S4: свои разделы — Pro; в бесплатной версии вместо алерта мягкий лист Pro.
    func newSectionAlert(isPresented: Binding<Bool>, title: Binding<String>, onCreate: @escaping (String) -> Void) -> some View {
        modifier(NewSectionFlow(isPresented: isPresented, title: title, onCreate: onCreate))
    }
}

private struct NewSectionFlow: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var title: String
    var onCreate: (String) -> Void
    @State private var showsAlert = false
    @State private var showsPro = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, open in
                guard open else { return }
                isPresented = false
                if ProAccess.isPro { showsAlert = true } else { showsPro = true }
            }
            .alert("Новый раздел", isPresented: $showsAlert) {
                TextField("Название", text: $title)
                Button("Создать") {
                    let clean = CustomTaxonomy.clean(title)
                    guard !clean.isEmpty else { return }
                    onCreate(clean)
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Например, «Парфюмерия» или «Для дома»")
            }
            .sheet(isPresented: $showsPro) {
                ProLimitSheet(typeTitle: "", limit: 0,
                              headline: "Свои разделы — в Pro",
                              message: "Парфюмерия, «Для дома» или что угодно своё — отдельным разделом на полке. Всё, что уже есть, остаётся с вами.")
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
                    HStack { ShelfBackButton(); Spacer(); ProfileHeaderButton() }.padding(.top, 4)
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
        shelf.filter { $0.customCategoryID.isEmpty && $0.zoneGroup == .other }
    }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { ShelfBackButton(); Spacer(); ProfileHeaderButton() }.padding(.top, 4)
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
                                Button("Удалить раздел", systemImage: "trash", role: .destructive) { sectionToDelete = custom; Haptics.warning() }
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
        Rectangle().fill(Color.bloomLine).frame(height: 1)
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
    @State private var categoryToEdit: CustomCategory?
    @State private var pendingSelectID: String?

    private func applyPendingSelection() {
        guard let id = pendingSelectID, sectionCustomCategories.contains(where: { $0.id == id }) else { return }
        filter = .custom(id)
        pendingSelectID = nil
    }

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
                    // Своя подкатегория — на уровне типов зоны (рядом с «Хайлайтер», «Тон», «Румяна»).
                    NewSubcategoryChip { showNewCategory = true }
                        .padding(.top, 6)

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
        .newSubcategoryFlow(isPresented: $showNewCategory, sectionKey: sectionKey) { custom in
            // Новая категория выбирается сразу (QA W5). Выбор ставим, когда она появилась в списке
            // и лист закрылся: иначе пересборка ряда чипов после сохранения сбрасывала его на «Все».
            pendingSelectID = custom.id
            filter = .custom(custom.id)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { applyPendingSelection() }
        }
        .onChange(of: sectionCustomCategories.map(\.id)) { old, new in
            // Только что созданная категория (в этом разделе, не старше 10 с) выбирается сразу.
            let added = Set(new).subtracting(old)
            if pendingSelectID == nil, let id = added.first,
               let c = sectionCustomCategories.first(where: { $0.id == id }), c.createdAt > Date.now.addingTimeInterval(-10) {
                pendingSelectID = id
            }
            applyPendingSelection()
        }
        .onAppear {
            // Только для проверки в симуляторе: сразу «+ Своя подкатегория».
            if ProcessInfo.processInfo.arguments.contains("-open-new-subcategory") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showNewCategory = true }
            }
            // Только для снимков: `-select-custom` — выбрать свою категорию, `-open-edit-category` — открыть «Изменить».
            if ProcessInfo.processInfo.arguments.contains("-select-custom"), let first = sectionCustomCategories.first {
                filter = .custom(first.id)
            }
            if ProcessInfo.processInfo.arguments.contains("-open-edit-category") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { categoryToEdit = sectionCustomCategories.first }
            }
        }
        .sheet(item: $categoryToEdit) { custom in
            // Один лист «Изменить»: название, значок, «Сохранить» и «Удалить категорию» (подтверждение внутри листа).
            SubcategoryEditorSheet(mode: .edit(custom), onDelete: { category in
                if filter == .custom(category.id) { filter = .all }
                CustomTaxonomy.deleteWithUndo(category: category, products: products, context: modelContext)
            })
        }
        .confirmationDialog(
            "Удалить свою категорию?",
            isPresented: Binding(get: { categoryToDelete != nil }, set: { if !$0 { categoryToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Удалить категорию", role: .destructive) {
                if let category = categoryToDelete {
                    if filter == .custom(category.id) { filter = .all }
                    CustomTaxonomy.deleteWithUndo(category: category, products: products, context: modelContext)
                }
                categoryToDelete = nil
            }
        } message: {
            Text("Средства не удалятся: останутся в этом разделе.")
        }
    }

    @ViewBuilder private func customCategoryActions(_ custom: CustomCategory) -> some View {
        Button("Изменить", systemImage: "pencil") { categoryToEdit = custom }
        Button("Удалить категорию", systemImage: "trash", role: .destructive) {
            categoryToDelete = custom
            Haptics.warning()
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            ShelfBackButton()
            Spacer()
            ShelfSortMenu(sort: $sort)
            RoundIconButton(systemName: "plus", label: "Добавить продукт") { showsAdd = true }
            ProfileHeaderButton()
        }
    }

    private var chips: some View {
        ScrollViewReader { proxy in
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                BloomChip(title: "Все \(sectionProducts.count)", isOn: filter == .all) { filter = .all }
                // Все типы зоны (и пустые): свои подкатегории стоят с ними в одном ряду, на том же уровне.
                ForEach(builtIn?.categories ?? []) { category in
                    let count = products(for: .builtIn(category)).count
                    BloomChip(title: count > 0 ? "\(category.title) \(count)" : category.title,
                              isOn: filter == .builtIn(category)) {
                        filter = .builtIn(category)
                    }
                }
                // QA V7: средства «Другого» этого раздела (например, после удаления своей категории) — отдельным чипом.
                if !(builtIn?.categories ?? []).contains(.other) {
                    let otherCount = products(for: .builtIn(.other)).count
                    if otherCount > 0 {
                        BloomChip(title: "\(ProductCategory.other.title) \(otherCount)", isOn: filter == .builtIn(.other)) {
                            filter = .builtIn(.other)
                        }
                    }
                }
                ForEach(sectionCustomCategories) { custom in
                    // QA V6: у пустой своей категории число не показываем, как у встроенных типов.
                    let customCount = products(for: .custom(custom.id)).count
                    CustomCategoryChip(title: customCount > 0 ? "\(custom.title) \(customCount)" : custom.title,
                                       symbol: custom.symbol,
                                       isOn: filter == .custom(custom.id)) { filter = .custom(custom.id) }
                        .contextMenu { customCategoryActions(custom) }
                    // У выбранной своей категории — явная кнопка «…»: один лист «Изменить» (название, значок, удаление).
                    if filter == .custom(custom.id) {
                        Button { categoryToEdit = custom } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color.bloomInk)
                                .frame(width: 36, height: 36)
                                .background(Color.bloomCard, in: Circle())
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Изменить свою категорию «\(custom.title)»")
                        .id("custom-actions")
                    }
                }
            }
            .padding(.horizontal, 24)
        }
        .padding(.horizontal, -24)
        // Выбранная своя категория стоит в конце ряда — прокручиваем к ней, чтобы «…» было видно.
        .onChange(of: filter) { _, new in
            if case .custom = new {
                withAnimation(.snappy) { proxy.scrollTo("custom-actions", anchor: .trailing) }
            }
        }
        .onAppear {
            if case .custom = filter {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { proxy.scrollTo("custom-actions", anchor: .trailing) }
            }
        }
        }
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
            .background(Color.bloomCard, in: Capsule())
        }
        .accessibilityLabel("Сортировка: \(sort.title)")
    }
}

// MARK: - Общие элементы списков средств

struct ProTag: View {
    var body: some View {
        Text("Pro")
            .font(.app(size: 10, weight: .bold))
            .foregroundStyle(Color.bloomOnAction)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.bloomAction, in: Capsule())
            .accessibilityLabel("Функция Pro")
    }
}

struct ProductRow: View {
    let product: Product

    private var rowMarks: [(String, Color)] {
        var result: [(String, Color)] = []
        // Монохром: без розового и фиолетового.
        if product.isFavorite { result.append(("heart.fill", Color.heartOn)) }
        // «Новое» — только статус (авто-значка на 7 дней больше нет); «Открыто» не показываем.
        if product.isOnShelf, ShelfPhase(product) == .new { result.append(("sparkle", Color.bloomMuted)) }
        if product.isBrandGift { result.append(("gift", Color.bloomMuted)) }
        if product.needsReview { result.append(("video", Color.bloomMuted)) }
        return result
    }

    private var rowMarkLabels: [String] {
        var result: [String] = []
        if product.isFavorite { result.append("Любимое") }
        if product.isOnShelf, ShelfPhase(product) == .new { result.append("Новое") }
        if product.isBrandGift { result.append("Подарок от бренда") }
        if product.needsReview { result.append("Сделать обзор") }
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

/// Широкая голубая плитка «Все средства · N» (дизайн r9): название слева, точечная цифра справа.
struct ShelfAllTile: View {
    var count: Int

    var body: some View {
        ShaderTile(shader: .sky, radius: 30, padding: 0) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Все средства")
                        .font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                    Text("на полке")
                        .font(.app(size: 15))
                        .foregroundStyle(Color(hex: 0x27305A))
                }
                Spacer(minLength: 8)
                DotNumber(text: "\(count)", size: 40)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .bottomLeading)
        }
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }
}
