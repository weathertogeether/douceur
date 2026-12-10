import SwiftUI
import SwiftData

struct ShelfView: View {
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @State private var searchText = ""
    @State private var group: BeautyGroup = .care
    @State private var area: BeautyArea = .face
    @State private var subcategory: ProductCategory?
    @State private var stateFilter: ProductState?
    @State private var showAdd = false
    @State private var showFilters = false
    @State private var showNotifications = false

    private var filtered: [Product] {
        products.filter { product in
            if product.category.group != group { return false }
            if group != .other && product.category.area != area { return false }
            if let subcategory, product.category != subcategory { return false }
            if let stateFilter, product.state != stateFilter { return false }
            guard !searchText.isEmpty else { return true }
            let query = searchText.lowercased()
            return product.name.lowercased().contains(query)
                || product.brand.lowercased().contains(query)
                || product.tags.contains { $0.lowercased().contains(query) }
        }
    }

    private var availableGroups: [BeautyGroup] {
        var groups: [BeautyGroup] = [.care, .makeup]
        if products.contains(where: { $0.category.group == .other }) {
            groups.append(.other)
        }
        return groups
    }

    private var availableSubcategories: [ProductCategory] {
        ProductCategory.allCases.filter { category in
            guard category.group == group else { return false }
            if group == .other { return category.area == nil }
            guard category.area == area else { return false }
            return products.contains { $0.category == category }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(spacing: 0) {
                    AppHeader(
                        title: "Моя полка",
                        subtitle: productCountTitle(products.count),
                        addAction: { showAdd = true },
                        notificationAction: { showNotifications = true }
                    )
                    ScrollView {
                        VStack(spacing: 14) {
                            searchField
                            categorySelectors
                            if products.isEmpty {
                                ContentUnavailableView(
                                    "Полка пуста",
                                    systemImage: "square.grid.2x2",
                                    description: Text("Добавьте первое средство кнопкой +")
                                )
                                .frame(minHeight: 360)
                            } else if filtered.isEmpty {
                                ContentUnavailableView(
                                    "В этой категории пока пусто",
                                    systemImage: "square.grid.2x2",
                                    description: Text("Выберите другой раздел или добавьте средство кнопкой +")
                                )
                                .frame(minHeight: 360)
                            } else {
                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                                    ForEach(filtered) { product in
                                        NavigationLink(destination: ProductDetailView(product: product)) {
                                            ProductCard(product: product)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 22)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAdd) {
                NavigationStack { AddProductView() }
            }
            .sheet(isPresented: $showFilters) {
                NavigationStack {
                    Form {
                        Picker("Состояние", selection: $stateFilter) {
                            Text("Все состояния").tag(ProductState?.none)
                            ForEach(ProductState.allCases) { state in
                                Text(state.title).tag(ProductState?.some(state))
                            }
                        }
                    }
                    .navigationTitle("Фильтр")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Готово") { showFilters = false }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
            .sheet(isPresented: $showNotifications) {
                NotificationsView()
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.appViolet)
            TextField("Найти средство", text: $searchText)
                .font(.app(size: 13, weight: .medium))
                .textInputAutocapitalization(.never)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.appSecondary)
                }
                .accessibilityLabel("Очистить поиск")
            }
            Button {
                showFilters = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.appInk)
            }
            .accessibilityLabel("Фильтр состояния")
        }
        .padding(.horizontal, 15)
        .frame(height: 46)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.8), lineWidth: 1)
        }
    }

    private var categorySelectors: some View {
        VStack(spacing: 12) {
            groupSelector
            if group != .other {
                areaSelector
            }
            if !availableSubcategories.isEmpty {
                subcategorySelector
            }
        }
    }

    private var groupSelector: some View {
        HStack(spacing: 8) {
            ForEach(availableGroups) { item in
                Button {
                    group = item
                    subcategory = nil
                } label: {
                    Text(item.title)
                        .font(.app(size: 13, weight: .semibold))
                        .foregroundStyle(group == item ? .white : Color.appInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 39)
                        .background(group == item ? Color.appInk : Color.appPaper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var areaSelector: some View {
        HStack(spacing: 8) {
            ForEach(BeautyArea.allCases) { item in
                Button {
                    area = item
                    subcategory = nil
                } label: {
                    HStack(spacing: 5) {
                        Text(item.title)
                        Text("\(areaCount(item))")
                            .font(.app(size: 10, weight: .medium))
                            .foregroundStyle(area == item ? Color.appViolet : Color.appSecondary)
                    }
                    .font(.app(size: 12, weight: area == item ? .semibold : .medium))
                    .foregroundStyle(area == item ? Color.appViolet : Color.appInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(area == item ? Color.appLavender : Color.appPaper, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityValue("\(areaCount(item))")
            }
        }
    }

    private var subcategorySelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                subcategoryButton(title: "Все", selected: subcategory == nil) {
                    subcategory = nil
                }
                ForEach(availableSubcategories) { item in
                    subcategoryButton(title: item.title, selected: subcategory == item) {
                        subcategory = item
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func subcategoryButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.app(size: 11, weight: .semibold))
                .foregroundStyle(selected ? .white : Color.appSecondary)
                .padding(.horizontal, 13)
                .frame(height: 32)
                .background(selected ? Color.appViolet : Color.appFaint, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func areaCount(_ area: BeautyArea) -> Int {
        products.filter { $0.category.group == group && $0.category.area == area }.count
    }
}

private struct ProductCard: View {
    let product: Product

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                ProductPhotoView(photoData: product.photoData, size: 120, cornerRadius: 18)
                    .frame(maxWidth: .infinity)
                    .frame(height: 139)
                if product.state.isActive, let days = product.daysUntilExpiry, days <= 30 {
                    Text(days < 0 ? "Срок прошёл" : "\(days) дн.")
                        .font(.app(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Color.appInk, in: Capsule())
                        .padding(10)
                } else if product.attitude == .favorite {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.appOrchid)
                        .padding(13)
                } else if product.quantity > 1 {
                    Text("×\(product.quantity)")
                        .font(.app(size: 12, weight: .semibold))
                        .foregroundStyle(Color.appInk)
                        .padding(13)
                }
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(product.name.isEmpty ? "Без названия" : product.name)
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(product.brand.isEmpty ? product.category.title : product.brand)
                    .font(.app(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.appSecondary)
                    .lineLimit(1)
                Text(product.state.title)
                    .font(.app(size: 10, weight: .semibold))
                    .foregroundStyle(product.state == .awaitingTesting ? Color.appViolet : Color.appInk)
                    .padding(.horizontal, 10)
                    .frame(height: 23)
                    .background(product.state == .awaitingTesting ? Color.appLavender : Color.appFaint, in: Capsule())
                    .padding(.top, 2)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: 79, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 218)
        .appCard(radius: 24)
    }
}

struct ProductRow: View {
    let product: Product

    var body: some View {
        HStack(spacing: 12) {
            ProductPhotoView(photoData: product.photoData, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(product.name.isEmpty ? "Без названия" : product.name)
                    .font(.app(size: 15, weight: .semibold))
                if !product.brand.isEmpty {
                    Text(product.brand)
                        .font(.app(size: 13))
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    Label(product.state.title, systemImage: product.state.systemImage)
                        .font(.app(size: 11))
                        .foregroundStyle(.secondary)
                    if product.rating > 0 {
                        Label("\(product.rating)", systemImage: "star.fill")
                            .font(.app(size: 11))
                            .foregroundStyle(Color.appOrchid)
                    }
                }
            }
            Spacer()
            if product.state.isActive, let days = product.daysUntilExpiry, days <= 30 {
                Text(days < 0 ? "срок прошёл" : "\(days) дн.")
                    .font(.app(size: 11, weight: .medium))
                    .foregroundStyle(Color.appViolet)
            }
        }
    }
}

struct ProductPhotoView: View {
    let photoData: Data?
    var size: CGFloat = 44
    var cornerRadius: CGFloat = 12

    var body: some View {
        if let photoData, let uiImage = UIImage(data: photoData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.appLavender)
                .frame(width: size, height: size)
                .overlay {
                    Image(systemName: "drop")
                        .font(.system(size: size * 0.25, weight: .medium))
                        .foregroundStyle(Color.appViolet.opacity(0.65))
                }
        }
    }
}
