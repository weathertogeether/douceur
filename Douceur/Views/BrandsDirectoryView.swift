import SwiftUI
import SwiftData

private enum BrandsMode: Hashable {
    case mine, directory
}

private struct BrandGroup: Identifiable {
    let id: String
    let brands: [Brand]
}

struct BrandsDirectoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var brands: [Brand]
    @Query private var products: [Product]
    @State private var searchText = ""
    /// Решение основательницы: по умолчанию весь справочник, «Мои» — вторым сегментом.
    @State private var mode: BrandsMode = ProcessInfo.processInfo.arguments.contains("-brands-mine") ? .mine : .directory
    @State private var showsAddBrand = false
    @State private var newBrandName = ""

    // MARK: Данные

    private var productsByBrand: [String: [Product]] {
        Dictionary(grouping: products.filter { !$0.brandKey.isEmpty }, by: \.brandKey)
    }

    /// Бренды, у которых есть средства. Если бренда нет в справочнике, создаётся временный (не сохраняется).
    private var ownedBrands: [Brand] {
        let byKey = Dictionary(brands.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        return productsByBrand.map { key, items in
            byKey[key] ?? Brand(name: items.first?.brand ?? key)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func matches(_ brand: Brand) -> Bool {
        let query = Brand.key(for: searchText)
        return query.isEmpty || BrandSearch.rank(name: brand.name, query: searchText) != nil
    }

    private var visibleMine: [Brand] {
        guard !Brand.key(for: searchText).isEmpty else { return ownedBrands }
        return BrandSearch.ranked(ownedBrands, query: searchText).map(\.brand)
    }

    private var visibleDirectory: [Brand] {
        brands.filter(matches)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var directoryGroups: [BrandGroup] {
        let query = Brand.key(for: searchText)
        if !query.isEmpty {
            // QA X7: при поиске — сначала начинающиеся с запроса, потом остальные совпадения.
            let ranked = BrandSearch.ranked(brands, query: searchText, isMine: \.isFavorite)
            // QA run 8, B4: «Начинаются с …» — только если с запроса начинается само название.
            let starts = ranked.filter { $0.rank <= 1 }.map(\.brand)
            let rest = ranked.filter { $0.rank > 1 }.map(\.brand)
            var groups: [BrandGroup] = []
            if !starts.isEmpty { groups.append(BrandGroup(id: L("Начинаются с «\(searchText.trimmingCharacters(in: .whitespaces))»"), brands: starts)) }
            if !rest.isEmpty { groups.append(BrandGroup(id: starts.isEmpty ? L("Подходят") : L("Ещё совпадения"), brands: rest)) }
            return groups
        }
        return Dictionary(grouping: visibleDirectory, by: groupKey)
            .map { BrandGroup(id: $0.key, brands: $0.value) }
            .sorted { $0.id.localizedCompare($1.id) == .orderedAscending }
    }

    private var favoriteBrands: [Brand] {
        brands.filter(\.isFavorite)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func count(for brand: Brand) -> Int { productsByBrand[brand.key]?.count ?? 0 }


    // MARK: Экран

    /// r24: «Мои бренды» в Профиле — экран внутри стека профиля, сразу на «Моих», с кнопкой «Назад».
    var embedded = false
    @Environment(\.dismiss) private var dismissScreen

    var body: some View {
        if embedded { page.hidesBloomTabBar() } else { NavigationStack { page } }
    }

    private var page: some View {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if embedded {
                            HStack { RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismissScreen() }; Spacer() }
                                .padding(.top, 8)
                        }
                        BloomTitle(title: embedded ? L("Мои бренды") : L("Бренды"))
                            .padding(.top, embedded ? 8 : 8)
                        searchField
                        if searchText.isEmpty { favoritesSection }
                        BloomSegmented(options: [(BrandsMode.directory, L("Все бренды · \(brands.count)")),
                                                 (.mine, L("Мои · \(ownedBrands.count)"))],
                                       selection: $mode)

                        if mode == .mine {
                            mineList
                        } else {
                            directoryList
                        }
                    }
                    .padding(.horizontal, 20)
                    // Запас под нижнее меню.
                    .padding(.bottom, BloomInsets.tabBar)
                }
                .scrollIndicators(mode == .directory ? .hidden : .automatic)
                .overlay(alignment: .trailing) {
                    if mode == .directory, searchText.isEmpty, directoryGroups.count > 1 {
                        alphabetIndex(proxy: proxy)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background { BloomBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showsAddBrand) {
                AddBrandView(initialName: newBrandName)
            }
            .onAppear { if embedded { mode = .mine } }
    }

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").accessibilityHidden(true)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.bloomMuted)
            TextField("", text: $searchText, prompt: Text(L("Найти бренд")).foregroundStyle(Color.bloomMuted))
                .submitLabel(.search)
                .font(.app(size: 16))
                .foregroundStyle(Color.bloomInk)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.bloomMuted)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Очистить поиск"))
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, searchText.isEmpty ? 18 : 4)
        .frame(height: 50)
        .bloomSurface(Capsule())
        .overlay(Capsule().stroke(Color.bloomLine))
    }

    /// Алфавитный указатель справочника: нажатие прокручивает к букве.
    private func alphabetIndex(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 1) {
            ForEach(directoryGroups) { group in
                Button {
                    withAnimation(.snappy) { proxy.scrollTo("letter-\(group.id)", anchor: .top) }
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    Text(group.id)
                        .font(.app(size: 11, weight: .semibold))
                        .foregroundStyle(Color.bloomMuted)
                        .frame(width: 20, height: 15)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Буква \(group.id)"))
            }
        }
        .padding(.trailing, 2)
    }

    // MARK: Любимые

    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Любимые бренды"))
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            if favoriteBrands.isEmpty {
                Text(L("Нажмите на сердечко у бренда, и он появится здесь и первым в подсказках."))
                    .font(.app(size: 15))
                    .foregroundStyle(Color.bloomMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(favoriteBrands) { brand in
                            NavigationLink(destination: BrandDetailView(brand: brand)) {
                                HStack(spacing: 8) {
                                    Monogram(name: brand.name, background: BloomTint.stable(for: brand.key).soft, size: 30)
                                    Text(brand.name)
                                        .font(.app(size: 15, weight: .semibold))
                                        .foregroundStyle(Color.bloomInk)
                                        .lineLimit(1)
                                }
                                .padding(.leading, 6)
                                .padding(.trailing, 16)
                                .frame(height: 44)
                                .bloomSurface(Capsule())
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -20)
            }
        }
    }

    private func heartButton(_ brand: Brand) -> some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                BrandFavorites.toggle(brand, context: modelContext)
            }
            Haptics.selection()
        } label: {
            Image(systemName: brand.isFavorite ? "heart.fill" : "heart")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(brand.isFavorite ? Color.heartOn : Color.heartOff)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(brand.isFavorite ? L("Убрать \(brand.name) из любимых") : L("Добавить \(brand.name) в любимые"))
    }

    /// Строка бренда: переход на страницу бренда и отдельная кнопка-сердечко.
    private func brandLine(_ brand: Brand) -> some View {
        HStack(spacing: 0) {
            NavigationLink(destination: BrandDetailView(brand: brand)) {
                brandRow(brand)
            }
            .buttonStyle(.plain)
            heartButton(brand)
                .padding(.trailing, -10)
        }
    }

    // MARK: Мои

    private var mineList: some View {
        VStack(spacing: 0) {
            if visibleMine.isEmpty {
                emptyText(searchText.isEmpty ? L("Пока пусто") : L("Не найдено"))
            }
            ForEach(visibleMine) { brand in
                brandLine(brand)
                divider
            }
            addOwnRow
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: Справочник

    private var directoryList: some View {
        VStack(alignment: .leading, spacing: 0) {
            if visibleDirectory.isEmpty {
                emptyText(L("Не найдено"))
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(directoryGroups) { group in
                    Text(group.id)
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                        .padding(.top, 14).padding(.bottom, 4)
                        .accessibilityAddTraits(.isHeader)
                        .id("letter-\(group.id)")
                    ForEach(group.brands) { brand in
                        brandLine(brand)
                        divider
                    }
                }
            }
            addOwnRow
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: Строки

    private var divider: some View {
        Rectangle().fill(Color.bloomLine).frame(height: 1)
    }

    private func emptyText(_ text: String) -> some View {
        VStack(spacing: 0) {
            Text(text)
                .font(.app(size: 15))
                .foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
            divider
        }
    }

    private func brandRow(_ brand: Brand) -> some View {
        let n = count(for: brand)
        return HStack(spacing: 14) {
            Monogram(name: brand.name, background: BloomTint.stable(for: brand.key).soft, size: 32)
            Text(brand.name)
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(1)
            Spacer(minLength: 8)
            if n > 0 {
                Text("\(n)")
                    .font(.app(size: 15))
                    .foregroundStyle(Color.bloomMuted)
                    .monospacedDigit()
            }
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(n > 0 ? "\(brand.name), \(BloomFormat.products(n))" : brand.name)
    }

    private var addOwnRow: some View {
        Button {
            newBrandName = searchText
            showsAddBrand = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus").accessibilityHidden(true)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 32, height: 32)
                    .background(Color.bloomCanvas, in: Circle())
                Text(L("Свой бренд"))
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                Spacer()
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomChevron)
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func groupKey(for brand: Brand) -> String {
        guard let first = brand.name.first else { return "#" }
        return first.isLetter ? String(first).uppercased() : "#"
    }
}

private enum BrandStats {
    static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(AppLocale.current))
    }
}

/// Первая буква бренда (Manrope) в пастельном круге.
struct Monogram: View {
    var name: String
    var background: Color
    var size: CGFloat

    var body: some View {
        Text(name.first.map { String($0).uppercased() } ?? "·")
            .font(.app(size: size >= 56 ? 20 : (size <= 32 ? 13 : 15), weight: .semibold))
            .foregroundStyle(Color.bloomInk)
            .frame(width: size, height: size)
            .background(background, in: Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - Страница бренда

struct BrandDetailView: View {
    let brand: Brand
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var products: [Product]
    @State private var showsAdd = false

    private var brandProducts: [Product] {
        products
            .filter { $0.brandKey == brand.key }
            .sorted { $0.createdAt > $1.createdAt }
    }

    private var activeCount: Int { brandProducts.filter { $0.state.isActive }.count }

    private var averageRating: Double? {
        let rated = brandProducts.filter { $0.rating > 0 }
        guard !rated.isEmpty else { return nil }
        return Double(rated.map(\.rating).reduce(0, +)) / Double(rated.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismiss() }
                    Spacer()
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                            BrandFavorites.toggle(brand, context: modelContext)
                        }
                        Haptics.selection()
                    } label: {
                        RoundIconLabel(systemName: brand.isFavorite ? "heart.fill" : "heart",
                                       color: brand.isFavorite ? Color.heartOn : .bloomMuted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Любимый бренд"))
                    .accessibilityValue(brand.isFavorite ? L("да") : L("нет"))
                    RoundIconButton(systemName: "plus", label: L("Добавить средство бренда \(brand.name)")) { showsAdd = true }
                }
                .padding(.top, 4)

                HStack(spacing: 14) {
                    Monogram(name: brand.name, background: BloomTint.stable(for: brand.key).soft, size: 56)
                    BloomTitle(title: brand.name)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }

                if !brandProducts.isEmpty {
                    statsTile
                }

                Button { showsAdd = true } label: {
                    Label(L("Новое средство \(brand.name)"), systemImage: "plus")
                        .lineLimit(1)
                        .padding(.horizontal, 16)
                }
                .buttonStyle(BloomPrimaryButtonStyle())
                .accessibilityHint(L("Бренд подставится автоматически"))

                if !brandProducts.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(brandProducts.enumerated()), id: \.element.id) { index, product in
                            NavigationLink(destination: ProductDetailView(product: product)) {
                                productRow(product)
                            }
                            .buttonStyle(.plain)
                            if index < brandProducts.count - 1 {
                                Rectangle().fill(Color.bloomLine).frame(height: 1)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                }

            }
            .padding(.horizontal, 20)
            .padding(.bottom, BloomInsets.tabBar)
        }
        .background { BloomBackground() }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsAdd) {
            NavigationStack { AddProductView(prefilledBrand: brand.name) }
        }
    }

    private var statsTile: some View {
        ShaderTile(shader: .compact, radius: 30, padding: 18) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    DotNumber(text: "\(activeCount)", size: 42)
                    Text(L("на полке"))
                        .font(.app(size: 13, weight: .medium))
                }
                Spacer()
                if let averageRating {
                    VStack(alignment: .trailing, spacing: 4) {
                        RatingInline(rating: averageRating, textSize: 17, dot: 7)
                        Text(L("оценка"))
                            .font(.app(size: 13, weight: .medium))
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("На полке \(BloomFormat.products(activeCount))") + (averageRating.map { L(", средняя оценка \(BrandStats.format($0))") } ?? ""))
    }

    private func productRow(_ product: Product) -> some View {
        HStack(spacing: 12) {
            ProductThumb(product: product, size: CGSize(width: 44, height: 44), radius: 14)
            VStack(alignment: .leading, spacing: 4) {
                Text(product.displayName)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                if product.state.isActive {
                    ExpiryChip(tone: product.expiryTone, text: product.expiryChipText)
                } else {
                    Text(product.title(of: product.state))
                        .font(.app(size: 15))
                        .foregroundStyle(Color.bloomMuted)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").accessibilityHidden(true)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.bloomChevron)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
