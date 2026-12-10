import SwiftUI
import SwiftData

struct ShelfView: View {
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @State private var showAdd = false
    @State private var showSearch = false
    @State private var showNotifications = false

    private var otherProducts: [Product] {
        products.filter { $0.category.group == .other }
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
                        searchAction: { showSearch = true },
                        notificationAction: { showNotifications = true }
                    )
                    ScrollView {
                        VStack(spacing: 0) {
                            HStack {
                                Text("Разделы")
                                    .font(.app(size: 12, weight: .medium))
                                    .foregroundStyle(Color.appSecondary)
                                Spacer()
                                Text("6 категорий")
                                    .font(.app(size: 11, weight: .semibold))
                                    .foregroundStyle(Color.appInk)
                            }
                            .padding(.bottom, 8)

                            if products.isEmpty {
                                Text("Начните с одного названия — остальное можно заполнить позже.")
                                    .font(.app(size: 13))
                                    .foregroundStyle(Color.appSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(14)
                                    .background(Color.appPaper, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .padding(.bottom, 10)
                            }

                            ForEach(TaxonomyCatalog.sections) { section in
                                NavigationLink(destination: ShelfSectionView(section: section)) {
                                    sectionRow(
                                        title: section.title,
                                        icon: section.systemImage,
                                        count: products.filter { $0.category.group == section.group && $0.category.area == section.area }.count
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            if !otherProducts.isEmpty {
                                NavigationLink(destination: ProductListView(title: "Другое", products: otherProducts)) {
                                    sectionRow(title: "Другое", icon: "square.grid.2x2", count: otherProducts.count)
                                }
                                .buttonStyle(.plain)
                            }

                            NavigationLink(destination: ProductListView(title: "Все средства", products: products)) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 7) {
                                        Image(systemName: "square.grid.2x2")
                                            .foregroundStyle(Color.appViolet)
                                        Text("Все средства")
                                            .font(.app(size: 21, weight: .bold))
                                        Text("Вся коллекция одним списком")
                                            .font(.app(size: 12))
                                            .foregroundStyle(Color.appSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Color.appInk)
                                        .frame(width: 40, height: 40)
                                        .background(.white.opacity(0.75), in: Circle())
                                }
                                .foregroundStyle(Color.appInk)
                                .padding(20)
                                .frame(minHeight: 128)
                                .background(
                                    LinearGradient(
                                        colors: [Color.appBlush, Color.appLavender],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    in: RoundedRectangle(cornerRadius: 24, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 20)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAdd) {
                NavigationStack { AddProductView() }
            }
            .sheet(isPresented: $showSearch) {
                NavigationStack { ProductSearchView() }
            }
            .sheet(isPresented: $showNotifications) {
                NotificationsView()
            }
        }
    }

    private func sectionRow(title: String, icon: String, count: Int) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.appSecondary)
                    .frame(width: 24)
                Text(title)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                Spacer()
                Text("\(count)")
                    .font(.app(size: 12))
                    .foregroundStyle(Color.appSecondary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.appSecondary)
            }
            .frame(minHeight: 57)
            Divider().overlay(Color.appFaint)
        }
    }
}

struct ShelfSectionView: View {
    let section: ShelfSection
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]
    @State private var showsAdd = false

    private var sectionProducts: [Product] {
        products.filter { $0.category.group == section.group && $0.category.area == section.area }
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(spacing: 0) {
                    HStack {
                        Text("Подкатегории")
                            .font(.app(size: 12))
                            .foregroundStyle(Color.appSecondary)
                        Spacer()
                        Text(productCountTitle(sectionProducts.count))
                            .font(.app(size: 11, weight: .semibold))
                    }
                    .padding(.bottom, 8)

                    ForEach(section.categories) { category in
                        let categoryProducts = sectionProducts.filter { $0.category == category }
                        NavigationLink(
                            destination: ProductListView(
                                title: category.title,
                                products: categoryProducts,
                                category: category
                            )
                        ) {
                            HStack(spacing: 14) {
                                Image(systemName: category.group == .care ? "drop" : "paintpalette")
                                    .frame(width: 24)
                                    .foregroundStyle(Color.appSecondary)
                                Text(category.title)
                                    .font(.app(size: 15, weight: .semibold))
                                    .foregroundStyle(Color.appInk)
                                Spacer()
                                Text("\(categoryProducts.count)")
                                    .font(.app(size: 12))
                                    .foregroundStyle(Color.appSecondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(Color.appSecondary)
                            }
                            .frame(minHeight: 55)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(category.title)
                        Divider().overlay(Color.appFaint)
                    }

                    NavigationLink(destination: ProductListView(title: section.title, products: sectionProducts)) {
                        HStack {
                            Text("Все средства раздела")
                                .font(.app(size: 14, weight: .semibold))
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .foregroundStyle(Color.appViolet)
                        .padding(16)
                        .background(Color.appLavender, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 20)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(section.title)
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
            NavigationStack { AddProductView() }
        }
    }
}

struct ProductRow: View {
    let product: Product

    var body: some View {
        HStack(spacing: 12) {
            ProductPhotoView(photoData: product.photoData, size: 54)
            VStack(alignment: .leading, spacing: 5) {
                Text(product.displayName)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.appInk)
                    .lineLimit(2)
                Text(product.brand.isEmpty ? (product.hasCategory ? product.category.title : "Без категории") : product.brand)
                    .font(.app(size: 12))
                    .foregroundStyle(Color.appSecondary)
                    .lineLimit(1)
                Label(product.state.title, systemImage: product.state.systemImage)
                    .font(.app(size: 11))
                    .foregroundStyle(Color.appSecondary)
                if product.state.isActive, let days = product.daysUntilExpiry, days <= 30 {
                    Text(days < 0 ? "Срок прошёл" : "Осталось \(days) дн.")
                        .font(.app(size: 10, weight: .medium))
                        .foregroundStyle(Color.appOrchid)
                }
            }
            Spacer(minLength: 4)
            VStack(spacing: 6) {
                if product.isNew {
                    Image(systemName: "star.fill").foregroundStyle(Color.appNewGreen)
                }
                if product.isFavorite {
                    Image(systemName: "heart.fill").foregroundStyle(Color.appOrchid)
                }
                if product.isBrandGift {
                    Image(systemName: "gift.fill").foregroundStyle(Color.appViolet)
                }
                if product.needsReview {
                    Image(systemName: "video.fill").foregroundStyle(Color.appInk)
                }
                Image(systemName: product.isOpened ? "seal.fill" : "seal")
                    .foregroundStyle(product.isOpened ? Color.appViolet : Color.appSecondary)
            }
            .font(.system(size: 11, weight: .semibold))
            .frame(width: 20)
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
