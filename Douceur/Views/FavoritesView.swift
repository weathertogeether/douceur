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
    @State private var addedName: String?

    private static func key(_ product: Product) -> String {
        product.brandKey + "|" + Brand.key(for: product.name)
    }

    /// Любимое = isFavorite или отношение «Любимое». Повторные покупки одного средства схлопываются в одну карточку.
    private var favorites: [FavoriteItem] {
        let counts = Dictionary(grouping: products, by: Self.key).mapValues(\.count)
        var seen = Set<String>()
        var result: [FavoriteItem] = []
        for product in products where product.isFavorite || product.attitude == .favorite {
            let key = Self.key(product)
            guard seen.insert(key).inserted else { continue }
            result.append(FavoriteItem(product: product, timesBought: counts[key] ?? 1))
        }
        return result
    }

    private func items(for filter: FavoritesFilter) -> [FavoriteItem] {
        switch filter {
        case .all: favorites
        case .care: favorites.filter { $0.product.category.group == .care }
        case .makeup: favorites.filter { $0.product.category.group == .makeup }
        }
    }

    private var filtered: [FavoriteItem] { items(for: filter) }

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
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    BloomTitle(title: "Любимое")
                        .padding(.top, 12)

                    if favorites.isEmpty {
                        emptyState("Пока пусто")
                    } else {
                        chips
                        if let best {
                            NavigationLink(destination: ProductDetailView(product: best.product)) {
                                bestCard(best)
                            }
                            .buttonStyle(.plain)
                        }
                        if filtered.isEmpty {
                            emptyState("Пока пусто")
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
                    }
                }
                .padding(.horizontal, 24)
                // Запас под нижнее меню.
                .padding(.bottom, 110)
            }
            .background { BloomBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Купить снова?",
                                isPresented: Binding(get: { buyAgainProduct != nil }, set: { if !$0 { buyAgainProduct = nil } }),
                                titleVisibility: .visible,
                                presenting: buyAgainProduct) { product in
                Button("Добавить новую упаковку") { buyAgain(product) }
                Button("Отмена", role: .cancel) {}
            } message: { product in
                Text("На полку добавится закрытая упаковка «\(product.displayName)» с сегодняшней датой покупки")
            }
            .alert("Добавлено на полку",
                   isPresented: Binding(get: { addedName != nil }, set: { if !$0 { addedName = nil } })) {
                Button("Хорошо", role: .cancel) {}
            } message: {
                Text(addedName ?? "")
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
                    if product.rating > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill").font(.system(size: 12, weight: .semibold))
                            Text(Double(product.rating).formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "ru_RU"))))
                                .font(.app(size: 13, weight: .medium))
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Оценка \(product.rating)")
                    }
                    Button { buyAgainProduct = product } label: {
                        Text("Купить снова")
                            .font(.app(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background(Color.bloomInk, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                    .accessibilityHint("Добавит новую упаковку на полку")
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
        .background(Color.white, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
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
            .background(Color.white, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    // MARK: Действия

    /// Новая закрытая упаковка того же средства.
    private func buyAgain(_ product: Product) {
        let copy = product.duplicate()
        copy.state = .closed
        copy.openingDate = nil
        copy.expiryDate = nil
        copy.purchaseDate = .now
        copy.lastUsedAt = nil
        copy.shipment = nil
        copy.isBrandGift = false
        copy.source = .bought
        copy.createdAt = .now
        modelContext.insert(copy)
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        addedName = "«\(product.displayName)» ждёт на полке закрытой упаковкой"
    }
}
