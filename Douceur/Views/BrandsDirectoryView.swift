import SwiftUI
import SwiftData

private struct BrandGroup: Identifiable {
    let id: String
    let brands: [Brand]
}

struct BrandsDirectoryView: View {
    @Query private var brands: [Brand]
    @Query private var products: [Product]
    @State private var searchText = ""
    @State private var showsAddBrand = false
    @State private var newBrandName = ""
    @State private var showsNotifications = false

    private var filteredBrands: [Brand] {
        let query = Brand.key(for: searchText)
        return brands
            .filter { query.isEmpty || Brand.key(for: $0.name).contains(query) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var groups: [BrandGroup] {
        Dictionary(grouping: filteredBrands, by: groupKey)
            .map { BrandGroup(id: $0.key, brands: $0.value) }
            .sorted { $0.id.localizedCompare($1.id) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(spacing: 0) {
                    AppHeader(
                        title: "Бренды",
                        subtitle: "\(brands.count) в справочнике · ваша коллекция",
                        addLabel: "Добавить бренд",
                        addAction: { showsAddBrand = true },
                        notificationAction: { showsNotifications = true }
                    )
                    searchField
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(groups) { group in
                                    Text(group.id)
                                        .font(.app(size: 11, weight: .semibold))
                                        .foregroundStyle(Color.appSecondary)
                                        .padding(.top, 20)
                                        .padding(.bottom, 7)
                                        .id(group.id)
                                    ForEach(group.brands) { brand in
                                        NavigationLink(destination: BrandDetailView(brand: brand)) {
                                            brandRow(brand)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                if filteredBrands.isEmpty {
                                    ContentUnavailableView(
                                        "Бренд не найден",
                                        systemImage: "magnifyingglass",
                                        description: Text("Можно добавить его в свой справочник бесплатно")
                                    )
                                    .frame(minHeight: 300)
                                }
                                Button {
                                    newBrandName = searchText
                                    showsAddBrand = true
                                } label: {
                                    Label("Добавить свой бренд · бесплатно", systemImage: "plus")
                                        .font(.app(size: 13, weight: .semibold))
                                        .foregroundStyle(Color.appViolet)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 48)
                                        .background(Color.appLavender, in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .padding(.vertical, 22)
                            }
                            .padding(.horizontal, 20)
                            .padding(.trailing, searchText.isEmpty ? 14 : 0)
                            .padding(.bottom, 20)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .overlay(alignment: .trailing) {
                            if searchText.isEmpty && groups.count > 1 {
                                VStack(spacing: 2) {
                                    ForEach(groups) { group in
                                        Button(group.id) {
                                            withAnimation { proxy.scrollTo(group.id, anchor: .top) }
                                        }
                                        .font(.app(size: 9, weight: .semibold))
                                        .foregroundStyle(Color.appViolet)
                                        .frame(width: 24, height: 16)
                                    }
                                }
                                .padding(.trailing, 2)
                            }
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showsNotifications) {
                NotificationsView()
            }
            .sheet(isPresented: $showsAddBrand) {
                AddBrandView(initialName: newBrandName)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.appSecondary)
            TextField("Найти бренд", text: $searchText)
                .font(.app(size: 14))
                .textInputAutocapitalization(.never)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.appSecondary)
                }
                .accessibilityLabel("Очистить поиск бренда")
            }
        }
        .padding(.horizontal, 15)
        .frame(height: 46)
        .background(Color.appPaper, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
    }

    private func brandRow(_ brand: Brand) -> some View {
        let count = products.filter { $0.brandKey == brand.key }.count
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(brand.name)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                    .lineLimit(1)
                Spacer()
                Text(productCountTitle(count))
                    .font(.app(size: 11))
                    .foregroundStyle(Color.appSecondary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.appSecondary)
            }
            .frame(minHeight: 51)
            Divider().overlay(Color.appFaint)
        }
    }

    private func groupKey(for brand: Brand) -> String {
        guard let first = brand.name.first else { return "#" }
        return first.isLetter ? String(first).uppercased() : "#"
    }

}

struct BrandDetailView: View {
    let brand: Brand
    @Query private var products: [Product]
    @State private var showsAdd = false
    @State private var showsShipments = false

    private var brandProducts: [Product] {
        products
            .filter { $0.brandKey == brand.key }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Button { showsAdd = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.appInk, in: Circle())
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Новое средство")
                                    .font(.app(size: 16, weight: .semibold))
                                Text("\(brand.name) подставится автоматически")
                                    .font(.app(size: 12))
                                    .foregroundStyle(Color.appSecondary)
                            }
                            Spacer()
                        }
                        .foregroundStyle(Color.appInk)
                        .padding(16)
                        .background(Color.appLavender.opacity(0.7), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Добавить средство бренда \(brand.name)")

                    Text("ВАШИ СРЕДСТВА")
                        .font(.app(size: 10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Color.appSecondary)
                        .padding(.top, 8)

                    if brandProducts.isEmpty {
                        ContentUnavailableView(
                            "Пока нет средств",
                            systemImage: "square.grid.2x2",
                            description: Text("Остальные поля при создании можно не заполнять")
                        )
                        .frame(minHeight: 230)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(brandProducts) { product in
                                NavigationLink(destination: ProductDetailView(product: product)) {
                                    ProductRow(product: product)
                                        .padding(14)
                                        .appCard(radius: 20)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button { showsShipments = true } label: {
                        HStack {
                            Label("Получения и сотрудничества", systemImage: "shippingbox")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.app(size: 13, weight: .semibold))
                        .foregroundStyle(Color.appInk)
                        .padding(16)
                        .background(Color.appPaper, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(brand.name)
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
            NavigationStack { AddProductView(prefilledBrand: brand.name) }
        }
        .sheet(isPresented: $showsShipments) {
            ShipmentsView()
        }
    }
}
