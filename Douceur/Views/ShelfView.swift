import SwiftUI
import SwiftData

/// «Моя полка» — каталог всех продуктов с быстрым поиском «У меня уже есть такое?».
struct ShelfView: View {
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @State private var searchText = ""
    @State private var stateFilter: ProductState?
    @State private var showAdd = false

    private var filtered: [Product] {
        products.filter { product in
            if let stateFilter, product.state != stateFilter { return false }
            guard !searchText.isEmpty else { return true }
            let query = searchText.lowercased()
            return product.name.lowercased().contains(query)
                || product.brand.lowercased().contains(query)
                || product.tags.contains { $0.lowercased().contains(query) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if products.isEmpty {
                    ContentUnavailableView(
                        "Полка пуста",
                        systemImage: "cabinet",
                        description: Text("Добавь первую баночку кнопкой +")
                    )
                } else {
                    List {
                        Picker("Фильтр", selection: $stateFilter) {
                            Text("Все состояния").tag(ProductState?.none)
                            ForEach(ProductState.allCases) { state in
                                Text(state.title).tag(ProductState?.some(state))
                            }
                        }
                        .pickerStyle(.menu)

                        ForEach(filtered) { product in
                            NavigationLink(destination: ProductDetailView(product: product)) {
                                ProductRow(product: product)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Моя полка")
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "У меня уже есть такое?"
            )
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Добавить продукт", systemImage: "plus") { showAdd = true }
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack { AddProductView() }
            }
        }
    }
}

struct ProductRow: View {
    let product: Product

    var body: some View {
        HStack(spacing: 12) {
            ProductPhotoView(photoData: product.photoData, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(product.name.isEmpty ? "Без названия" : product.name)
                    .font(.headline)
                if !product.brand.isEmpty {
                    Text(product.brand)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    Label(product.state.title, systemImage: product.state.systemImage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if product.rating > 0 {
                        Label("\(product.rating)", systemImage: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                    }
                }
            }
            Spacer()
            if product.state.isActive, let days = product.daysUntilExpiry, days <= 30 {
                Text(days < 0 ? "просрочено" : "\(days) дн.")
                    .font(.caption)
                    .foregroundStyle(days <= 7 ? .red : .orange)
            }
        }
    }
}

struct ProductPhotoView: View {
    let photoData: Data?
    var size: CGFloat = 44

    var body: some View {
        if let photoData, let uiImage = UIImage(data: photoData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(.quaternary)
                .frame(width: size, height: size)
                .overlay {
                    Image(systemName: "drop")
                        .foregroundStyle(.secondary)
                }
        }
    }
}
