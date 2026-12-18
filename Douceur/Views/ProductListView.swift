import SwiftUI
import SwiftData

struct ProductListView: View {
    let title: String
    let products: [Product]
    var category: ProductCategory?
    var customCategoryID: String = ""
    var brand: String = ""
    var emptyArt: String = "empty-shelf"
    var emptyTitle: String = "Пока нет средств"
    var emptyMessage: String = "Добавьте первое средство кнопкой +"
    /// Чипы «Все N / Тестирую N» (для «Все средства»).
    var showsTestingFilter = false
    /// Персонаж в пустом состоянии — только там, где ещё ничего нет (фильтр «В поездку»).
    var showsOrbWhenEmpty = false
    /// Закончившиеся — фильтр «Обновить» (для «Все средства»).
    var refillProducts: [Product] = []
    /// «+» сразу ставит отметку «Беру в поездки».
    var prefillTravel = false

    private enum ListFilter { case all, testing, refill, travel }

    @State private var showsAdd = false
    @State private var sort: ShelfSort = .expiry
    @State private var filter: ListFilter = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-list-travel") { return .travel }
        return args.contains("-list-refill") ? .refill : .all
    }()

    /// Отмеченные «Беру в поездки» (решение основательницы: фильтр в «Все средства» вместо плитки).
    private var travel: [Product] { products.filter(\.isTravel) }

    private var testing: [Product] { products.filter { $0.state.modernized == .testing } }
    private var visible: [Product] {
        switch filter {
        case .all: products
        case .testing: testing
        case .refill: refillProducts
        case .travel: travel
        }
    }

    private var gridEmptyTitle: String { filter == .travel ? "В поездку пока ничего" : emptyTitle }
    private var gridEmptyMessage: String {
        filter == .travel ? "Включите «Беру в поездки» в карточке средства — оно появится в этом фильтре" : emptyMessage
    }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        ShelfBackButton()
                        Spacer()
                        if products.count > 1 { ShelfSortMenu(sort: $sort) }
                        RoundIconButton(systemName: "plus", label: "Добавить продукт") { showsAdd = true }
                        ProfileHeaderButton()
                    }
                    .padding(.top, 4)

                    BloomTitle(title: title).padding(.top, 14)

                    if showsTestingFilter {
                        ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            BloomChip(title: "Все \(products.count)", isOn: filter == .all) { filter = .all }
                            // Всегда виден, даже пустой: так отметку «Беру в поездки» можно найти.
                            BloomChip(title: travel.isEmpty ? "В поездку" : "В поездку \(travel.count)", isOn: filter == .travel) { filter = .travel }
                            if !testing.isEmpty {
                                BloomChip(title: "Тестирую \(testing.count)", isOn: filter == .testing) { filter = .testing }
                            }
                            if !refillProducts.isEmpty {
                                BloomChip(title: "Пора обновить \(refillProducts.count)", isOn: filter == .refill) { filter = .refill }
                            }
                        }
                        .padding(.horizontal, 24)
                        }
                        .scrollIndicators(.hidden)
                        .padding(.horizontal, -24)
                        .padding(.top, 14)
                    }

                    if let category {
                        NavigationLink(destination: RatingsView(category: category)) {
                            ShelfCard {
                                BloomRow(icon: "chart.bar", tint: .lime, title: "Лучшие средства") { EmptyView() }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Лучшие средства")
                        .padding(.top, 14)
                    }

                    ShelfProductGrid(products: sort.apply(to: visible), emptyArt: emptyArt,
                                     emptyTitle: gridEmptyTitle, emptyMessage: gridEmptyMessage,
                                     showsOrb: showsOrbWhenEmpty || filter == .travel)
                        .padding(.top, 14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsAdd) {
            NavigationStack {
                AddProductView(prefilledBrand: brand, prefilledCategory: category, prefilledCustomCategoryID: customCategoryID,
                               prefilledTravel: prefillTravel || filter == .travel)
            }
        }
    }
}

/// Сетка карточек средств в две колонки (раздел, «Все средства», «Тестирую», списки).
struct ShelfProductGrid: View {
    let products: [Product]
    var emptyArt: String = "empty-shelf"
    var emptyTitle: String = "Пока нет средств"
    var emptyMessage: String = "Добавьте первое средство кнопкой +"
    var showsOrb = false
    var onAdd: (() -> Void)?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        if products.isEmpty {
            VStack(spacing: 0) {
                if showsOrb {
                    OrbEmptyState(title: emptyTitle, message: emptyMessage)
                } else {
                    QuietEmptyState(title: emptyTitle, message: emptyMessage)
                }
                if let onAdd {
                    Button("Добавить средство", action: onAdd)
                        .buttonStyle(BloomPrimaryButtonStyle())
                        .padding(.horizontal, 24)
                        .padding(.bottom, 20)
                }
            }
            .frame(maxWidth: .infinity)
            .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(products) { product in
                    NavigationLink(destination: ProductDetailView(product: product)) {
                        ShelfProductCard(product: product)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Карточка средства: фото на цветной подложке, название, бренд, срок внизу.
struct ShelfProductCard: View {
    @Environment(\.modelContext) private var modelContext
    let product: Product

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geo in
                ProductThumb(product: product, tint: product.tint, size: geo.size, radius: 16)
            }
            .frame(height: 122)
            // r14: статус и значки видны прямо на плитке (A — на фото, B — строкой под брендом).
            .overlay { GridMarksOverlayA(product: product) }
            // Ревью r10: «65%» — тонкой полосой под фото, а не поверх флакона.
            // Место под полосу есть у всех плиток — чтобы карточки в ряду были одной высоты.
            let showsRemaining = product.isOnShelf && product.isOpened && product.remainingPercent < 100
            RemainingLine(percent: product.remainingPercent)
                .padding(.horizontal, 6)
                .padding(.top, 8)
                .opacity(showsRemaining ? 1 : 0)
                .accessibilityHidden(!showsRemaining)

            VStack(alignment: .leading, spacing: 2) {
                Text(product.displayName)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if !product.brand.isEmpty {
                    HStack(spacing: 6) {
                        if product.supportsShade, !product.shadeHex.isEmpty {
                            ShadeSwatch(hex: product.shadeHex, size: 12)
                        }
                        Text(product.brand)
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomMuted)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                if product.state.isActive {
                    // Чип только если есть срок: «Без срока» / «Не вскрыто» не показываем.
                    if product.daysUntilExpiry != nil {
                        ExpiryChip(tone: product.expiryTone, text: product.expiryChipText)
                    }
                } else {
                    ExpiryChip(tone: .neutral, text: product.state.title)
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .frame(height: 118, alignment: .top)
        }
        .padding(8)
        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
        .productContextMenu(product)
    }
}

struct ProductSearchView: View {
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    /// Поле поиска сразу в фокусе, с клавиатурой (NEW-14).
    @State private var searchActive = false

    private var results: [Product] {
        let query = Brand.key(for: searchText)
        guard !query.isEmpty else { return products }
        return products.filter {
            Brand.key(for: $0.name).contains(query)
                || Brand.key(for: $0.brand).contains(query)
                || Brand.key(for: $0.storageLocation).contains(query)
                || $0.tags.contains { Brand.key(for: $0).contains(query) }
        }
    }

    var body: some View {
        List(results) { product in
            NavigationLink(destination: ProductDetailView(product: product)) {
                ProductRow(product: product)
            }
            .productContextMenu(product)
        }
        .overlay {
            if results.isEmpty {
                ContentUnavailableView(
                    "Ничего не найдено",
                    systemImage: "magnifyingglass",
                    description: Text("Попробуйте другое название или бренд")
                )
            }
        }
        .navigationTitle("Поиск")
        .searchable(text: $searchText, isPresented: $searchActive, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Найти средство")
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            searchActive = true
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово") { dismiss() }
            }
        }
    }
}
