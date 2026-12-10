import SwiftUI
import SwiftData

struct ProductListView: View {
    let title: String
    let products: [Product]
    var category: ProductCategory?
    var brand: String = ""

    @State private var showsAdd = false

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text(productCountTitle(products.count))
                            .font(.app(size: 12, weight: .medium))
                            .foregroundStyle(Color.appSecondary)
                        Spacer()
                    }

                    if let category {
                        NavigationLink(destination: RatingsView(category: category)) {
                            HStack {
                                Label("Лучшие средства", systemImage: "chart.bar.fill")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .font(.app(size: 14, weight: .semibold))
                            .foregroundStyle(Color.appViolet)
                            .padding(16)
                            .background(Color.appLavender, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if products.isEmpty {
                        ContentUnavailableView(
                            "Пока нет средств",
                            systemImage: "square.grid.2x2",
                            description: Text("Добавьте первое средство кнопкой +")
                        )
                        .frame(minHeight: 330)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(products) { product in
                                NavigationLink(destination: ProductDetailView(product: product)) {
                                    ProductRow(product: product)
                                        .padding(14)
                                        .appCard(radius: 20)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showsAdd = true } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Добавить продукт")
            }
        }
        .sheet(isPresented: $showsAdd) {
            NavigationStack {
                AddProductView(prefilledBrand: brand, prefilledCategory: category)
            }
        }
    }
}

struct ProductSearchView: View {
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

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
        .searchable(text: $searchText, prompt: "Найти средство")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово") { dismiss() }
            }
        }
    }
}
