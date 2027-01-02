import SwiftUI
import SwiftData

private enum FavoritesFilter: Hashable {
    case all, care, makeup
}

/// Одно любимое средство: самая свежая покупка и сколько раз его брали.
private struct FavoriteItem: Identifiable {
    let product: Product
    let timesBought: Int
    var id: PersistentIdentifier { product.persistentModelID }
}

struct FavoritesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @State private var filter: FavoritesFilter = .all
    @State private var buyAgainProduct: Product?

    private static func key(_ product: Product) -> String {
        product.brandKey + "|" + Brand.key(for: product.name)
    }

    /// Любимое = isFavorite или отношение «Любимое». Повторные покупки одного средства схлопываются в одну карточку.
    private var allFavorites: [FavoriteItem] {
        let counts = Dictionary(grouping: products, by: Self.key).mapValues { $0.map(\.packCount).reduce(0, +) }
        var seen = Set<String>()
        var result: [FavoriteItem] = []
        // Сначала то, что на полке: если такое же средство есть и в архиве, показываем живую карточку.
        let ordered = products.filter(\.isOnShelf) + products.filter { !$0.isOnShelf }
        for product in ordered where product.isFavorite || product.attitude == .favorite {
            let key = Self.key(product)
            guard seen.insert(key).inserted else { continue }
            result.append(FavoriteItem(product: product, timesBought: counts[key] ?? 1))
        }
        return result
    }

    /// Любимое на полке.
    private var favorites: [FavoriteItem] { allFavorites.filter { $0.product.isOnShelf } }
    /// Любимое, которое закончилось («Обновить» или архив): «Нет на полке · Купить снова?».
    private var gone: [FavoriteItem] { applyFilter(allFavorites.filter { !$0.product.isOnShelf && $0.product.isRecentlyGone }) }

    private func applyFilter(_ list: [FavoriteItem]) -> [FavoriteItem] {
        switch filter {
        case .all: list
        case .care: list.filter { $0.product.zoneGroup == .care }
        case .makeup: list.filter { $0.product.zoneGroup == .makeup }
        }
    }

    private var filtered: [FavoriteItem] { applyFilter(favorites) }

    var body: some View {
        NavigationStack {
          ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .center) {
                        BloomTitle(title: L("Любимое"))
                        ProfileHeaderButton()
                    }
                    .padding(.top, 8)

                    if allFavorites.isEmpty {
                        emptyState(L("Нажмите на сердечко в карточке средства, и оно появится здесь"))
                    } else {
                        BloomSwitch(options: [(FavoritesFilter.all, L("Все")), (.care, L("Уход")), (.makeup, L("Косметичка"))],
                                    selection: $filter)
                        if filtered.isEmpty {
                            if gone.isEmpty { emptyState(L("Пока пусто")) }
                        } else {
                            // Все плитки одинаковые; оценку 5 отличают только цветные звёзды.
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                ForEach(filtered) { item in
                                    NavigationLink(destination: ProductDetailView(product: item.product)) {
                                        ProductTile(product: item.product, footer: .rating, showsFavorite: false)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        if !gone.isEmpty { goneBlock.padding(.top, 8).id("gone") }
                    }
                }
                .padding(.horizontal, 24)
                // Запас под нижнее меню.
                .padding(.bottom, BloomInsets.tabBar)
                // Как у полки: днём пыльно-розовый, в тёмной теме лилово-фиолетовый.
                .background(alignment: .top) {
                    TopBackdrop { ShelfCalmBackdrop(day: "fav-calm.jpg", night: "fav-calm-night.jpg") }.frame(height: 250)
                }
            }
            .background { BloomBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $buyAgainProduct) { BuyAgainSheet(product: $0) }
            .onAppear {
                // Только для проверки в симуляторе: `-favorites-gone` прокручивает к «Нет на полке».
                if ProcessInfo.processInfo.arguments.contains("-favorites-gone") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { proxy.scrollTo("gone", anchor: .center) }
                }
            }
          }
        }
    }

    // MARK: Части

    private func emptyState(_ text: String) -> some View {
        VStack(spacing: 12) {
            TravelOrb(size: 64)
            Text(text)
            .font(.app(size: 15))
            .foregroundStyle(Color.bloomMuted)
            .multilineTextAlignment(.center)
        }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .padding(.horizontal, 20)
            .bloomSurface(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    /// «Нет на полке»: любимое закончилось. Не утверждаем — спрашиваем: «Купить снова?»
    private var goneBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Нет на полке"))
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(gone.enumerated()), id: \.element.id) { i, item in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                    HStack(spacing: 12) {
                        NavigationLink(destination: ProductDetailView(product: item.product)) {
                            HStack(spacing: 12) {
                                ProductThumb(product: item.product, size: CGSize(width: 44, height: 44), radius: 14)
                                    .opacity(0.85)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.product.displayName).font(.app(size: 17, weight: .semibold))
                                        .foregroundStyle(Color.bloomInk).lineLimit(2).minimumScaleFactor(0.85)
                                        .multilineTextAlignment(.leading)
                                    Text(item.product.brand.isEmpty ? item.product.typeTitle : item.product.brand)
                                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                                }
                                Spacer(minLength: 4)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button { buyAgainProduct = item.product } label: {
                            Text(L("Купить снова?"))
                                .font(.app(size: 13, weight: .semibold))
                                .lineLimit(1).fixedSize()
                                .foregroundStyle(Color.bloomInk)
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .overlay(Capsule().strokeBorder(Color.bloomInk, lineWidth: 1.2))
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("Купить снова, \(item.product.displayName)"))
                        .accessibilityHint(L("Вернёт карточку на полку с новыми датами"))
                    }
                    .frame(minHeight: 64)
                }
            }
            .padding(.horizontal, 16)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
    }
}
