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

    /// Лучшее на полке: выше оценка, затем чаще покупали, затем недавно пользовались.
    private var best: FavoriteItem? {
        filtered.max { a, b in
            if a.product.rating != b.product.rating { return a.product.rating < b.product.rating }
            if a.timesBought != b.timesBought { return a.timesBought < b.timesBought }
            return (a.product.lastUsedAt ?? .distantPast) < (b.product.lastUsedAt ?? .distantPast)
        }
    }

    private var rest: [FavoriteItem] {
        guard let best else { return filtered }
        return filtered.filter { $0.id != best.id }
    }

    var body: some View {
        NavigationStack {
          ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .center) {
                        BloomTitle(title: "Любимое")
                        ProfileHeaderButton()
                    }
                    .padding(.top, 8)

                    if allFavorites.isEmpty {
                        emptyState("Нажмите на сердечко в карточке средства, и оно появится здесь")
                    } else {
                        chips
                        if let best {
                            NavigationLink(destination: ProductDetailView(product: best.product)) {
                                bestCard(best)
                            }
                            .buttonStyle(.plain)
                        }
                        if filtered.isEmpty {
                            if gone.isEmpty { emptyState("Пока пусто") }
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                ForEach(rest) { item in
                                    NavigationLink(destination: ProductDetailView(product: item.product)) {
                                        gridCard(item)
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

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                BloomChip(title: "Все", isOn: filter == .all) { withAnimation(.snappy) { filter = .all } }
                BloomChip(title: "Уход", isOn: filter == .care) { withAnimation(.snappy) { filter = .care } }
                BloomChip(title: "Косметичка", isOn: filter == .makeup) { withAnimation(.snappy) { filter = .makeup } }
            }
            .padding(.vertical, 3)
        }
        .scrollClipDisabled()
    }

    /// Единственная сочная плашка экрана: шейдер «Два пятна», белый текст.
    private func bestCard(_ item: FavoriteItem) -> some View {
        let product = item.product
        return ShaderTile(shader: .warm, radius: 30, padding: 16) {
            HStack(alignment: .center, spacing: 16) {
                ProductThumb(product: product, size: CGSize(width: 96, height: 112), radius: 22)
                    .background(Color.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                VStack(alignment: .leading, spacing: 8) {
                    Text(product.displayName)
                        .font(.app(size: 17, weight: .semibold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                    if !product.brand.isEmpty {
                        Text(product.brand).font(.app(size: 15)).foregroundStyle(Color.bloomAuraText).lineLimit(1)
                    }
                    if product.rating > 0 {
                        RatingInline(rating: Double(product.rating))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func gridCard(_ item: FavoriteItem) -> some View {
        let product = item.product
        return VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                ProductThumb(product: product, size: CGSize(width: geo.size.width, height: geo.size.height), radius: 18)
            }
            .aspectRatio(1.42, contentMode: .fit)
            VStack(alignment: .leading, spacing: 2) {
                Text(product.displayName)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                Text(product.brand.isEmpty ? " " : product.brand)
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
                    .lineLimit(1)
            }
            .padding(.horizontal, 4)
        }
        .padding(8)
        .padding(.bottom, 6)
        .background(PastelAuraFill(cornerRadius: 26, variant: product.name.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 2))
    }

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
            .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    /// «Нет на полке»: любимое закончилось. Не утверждаем — спрашиваем: «Купить снова?»
    private var goneBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Нет на полке")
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
                                        .foregroundStyle(Color.bloomInk).lineLimit(1)
                                    Text(item.product.brand.isEmpty ? item.product.category.title : item.product.brand)
                                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                                }
                                Spacer(minLength: 4)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button { buyAgainProduct = item.product } label: {
                            Text("Купить снова?")
                                .font(.app(size: 13, weight: .semibold))
                                .foregroundStyle(Color.bloomInk)
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .overlay(Capsule().strokeBorder(Color.bloomInk, lineWidth: 1.2))
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Купить снова, \(item.product.displayName)")
                        .accessibilityHint("Вернёт карточку на полку с новыми датами")
                    }
                    .frame(minHeight: 64)
                }
            }
            .padding(.horizontal, 16)
            .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
        }
    }
}
