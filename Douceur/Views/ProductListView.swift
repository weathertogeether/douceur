import SwiftUI
import SwiftData

struct ProductListView: View {
    let title: String
    let products: [Product]
    var category: ProductCategory?
    var customCategoryID: String = ""
    var brand: String = ""
    var emptyArt: String = "empty-shelf"
    var emptyTitle: String = L("Пока нет средств")
    var emptyMessage: String = L("Добавьте первое средство кнопкой +")
    /// Чипы «Все N / Тестирую N» (для «Все средства»).
    var showsTestingFilter = false
    /// Персонаж в пустом состоянии — только там, где ещё ничего нет.
    var showsOrbWhenEmpty = false
    /// Закончившиеся — фильтр «Обновить» (для «Все средства»).
    var refillProducts: [Product] = []
    private enum ListFilter { case all, testing, refill }

    @State private var showsAdd = false
    @State private var sort: ShelfSort = .expiry
    @State private var filter: ListFilter = {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-list-refill") ? .refill : .all
    }()

    private var testing: [Product] { products.filter { $0.state.modernized == .testing } }
    private var visible: [Product] {
        switch filter {
        case .all: products
        case .testing: testing
        case .refill: refillProducts
        }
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
                        RoundIconButton(systemName: "plus", label: L("Добавить средство")) { showsAdd = true }
                        ProfileHeaderButton()
                    }
                    .padding(.top, 4)

                    BloomTitle(title: title).padding(.top, 14)

                    if showsTestingFilter {
                        ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            BloomChip(title: L("Все \(products.count)"), isOn: filter == .all) { filter = .all }
                            if !testing.isEmpty {
                                BloomChip(title: L("Тестирую \(testing.count)"), isOn: filter == .testing) { filter = .testing }
                            }
                            if !refillProducts.isEmpty {
                                BloomChip(title: L("Пора обновить \(refillProducts.count)"), isOn: filter == .refill) { filter = .refill }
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
                                BloomRow(icon: "chart.bar", tint: .mint, title: L("Лучшие средства")) { EmptyView() }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("Лучшие средства"))
                        .padding(.top, 14)
                    }

                    ShelfProductGrid(products: sort.apply(to: visible), emptyArt: emptyArt,
                                     emptyTitle: emptyTitle, emptyMessage: emptyMessage,
                                     showsOrb: showsOrbWhenEmpty)
                        .padding(.top, 14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, BloomInsets.tabBar)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsAdd) {
            NavigationStack {
                AddProductView(prefilledBrand: brand, prefilledCategory: category, prefilledCustomCategoryID: customCategoryID)
            }
        }
    }
}

/// Сетка карточек средств в две колонки (раздел, «Все средства», «Тестирую», списки).
struct ShelfProductGrid: View {
    let products: [Product]
    var emptyArt: String = "empty-shelf"
    var emptyTitle: String = L("Пока нет средств")
    var emptyMessage: String = L("Добавьте первое средство кнопкой +")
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
                    Button(L("Добавить средство"), action: onAdd)
                        .buttonStyle(BloomPrimaryButtonStyle())
                        .padding(.horizontal, 24)
                        .padding(.bottom, 20)
                }
            }
            .frame(maxWidth: .infinity)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(products) { product in
                    NavigationLink(destination: ProductDetailView(product: product)) {
                        // 27.12: общая плитка с фото до края, как на полке и в «Любимом».
                        ProductTile(product: product)
                    }
                    .buttonStyle(.plain)
                    .productContextMenu(product)
                }
            }
        }
    }
}
