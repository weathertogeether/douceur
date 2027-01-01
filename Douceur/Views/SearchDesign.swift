import SwiftUI
import SwiftData

// MARK: - Поиск (r15, вариант б: строка вверху полки → полноэкранный поиск)

/// Стеклянный круг для кнопок шапки карточки. Решение основательницы r16: стекло плотнее макета,
/// чтобы значок читался на любом фото — на iOS 26 обычное «жидкое стекло» с белой подложкой,
/// на iOS 17–18 — плотный материал.
struct GlassCircleBackground: ViewModifier {
    var enabled: Bool
    var fill: Color = .bloomCard

    func body(content: Content) -> some View {
        if !enabled {
            content.background(fill, in: Circle()).bloomCardShadow()
        } else if #available(iOS 26.0, *) {
            content
                .background(Color(light: Color.white.opacity(0.55), dark: Color.bloomCanvas.opacity(0.5)), in: Circle())
                .glassEffect(.regular.interactive(), in: Circle())
        } else {
            content
                .background(Color(light: Color.white.opacity(0.5), dark: Color.bloomCanvas.opacity(0.45)), in: Circle())
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 0.6))
                .shadow(color: Color.bloomShadow.opacity(0.06), radius: 6, y: 2)
        }
    }
}

private struct HeaderGlassKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var headerGlass: Bool {
        get { self[HeaderGlassKey.self] }
        set { self[HeaderGlassKey.self] = newValue }
    }
}

// MARK: Фильтры

private enum SearchArea: String, CaseIterable { case care = "Уход", makeup = "Косметичка", custom = "Свои категории" }

/// Экран поиска: поле, недавние запросы, чипы фильтров; ниже — результаты (средства и бренды).
struct SearchScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var products: [Product]
    @Query(sort: \Brand.name) private var brands: [Brand]

    @State private var query: String = DebugArgs.value("-search-text") ?? ""
    @State private var area: SearchArea? = nil
    @State private var phases: Set<ShelfPhase> = ProcessInfo.processInfo.arguments.contains("-search-filter") ? [.open] : []
    @State private var marks: Set<ProductMark> = ProcessInfo.processInfo.arguments.contains("-search-filter") ? [.favorite] : []
    /// Недавние запросы — до 6, новые сверху, хранятся на устройстве.
    @AppStorage("search-recent") private var recentRaw = ""
    @State private var showsFilterPanel = false
    @FocusState private var focused: Bool

    private var recent: [String] { recentRaw.split(separator: "\n").map(String.init).filter { !$0.isEmpty } }

    private func remember(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        var list = recent.filter { $0.lowercased() != t.lowercased() }
        list.insert(t, at: 0)
        recentRaw = list.prefix(6).joined(separator: "\n")
    }

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    private var hasFilters: Bool { area != nil || !phases.isEmpty || !marks.isEmpty }
    private var showsResults: Bool { !trimmed.isEmpty || hasFilters }

    private var productResults: [Product] {
        products.filter { p in
            guard p.state.isActive || phases.contains(.finished) else { return false }
            if !trimmed.isEmpty {
                let hay = [p.name, p.brand, p.hasCategory ? p.category.title : "", p.shade].joined(separator: " ").lowercased()
                guard hay.contains(trimmed) else { return false }
            }
            if let area {
                switch area {
                case .care: guard p.customCategoryID.isEmpty, p.category.group == .care else { return false }
                case .makeup: guard p.customCategoryID.isEmpty, p.category.group == .makeup else { return false }
                case .custom: guard !p.customCategoryID.isEmpty else { return false }
                }
            }
            if !phases.isEmpty, !phases.contains(ShelfPhase(p)) { return false }
            if !marks.isEmpty, !marks.allSatisfy({ $0.isOn(p) }) { return false }
            return true
        }
        .sorted { $0.name < $1.name }
    }

    /// Бренды по запросу: сначала те, что на полке, потом любимые, потом начинающиеся с запроса.
    /// Справочник большой (~2000), поэтому рисуем первые `brandPreview`, остальные — по «Показать все».
    private var brandResults: [(String, Int)] {
        guard !trimmed.isEmpty else { return [] }
        var onShelf: [String: Int] = [:]
        for p in products where p.state.isActive && !p.brand.isEmpty { onShelf[p.brand, default: 0] += 1 }
        var favorites = Set<String>()
        var seen = Set<String>()
        var names: [String] = []
        for b in brands where b.name.lowercased().contains(trimmed) {
            if b.isFavorite { favorites.insert(b.name) }
            if seen.insert(b.name.lowercased()).inserted { names.append(b.name) }
        }
        for p in products where !p.brand.isEmpty && p.brand.lowercased().contains(trimmed) {
            if seen.insert(p.brand.lowercased()).inserted { names.append(p.brand) }
        }
        func rank(_ n: String) -> Int {
            if onShelf[n] != nil { return 0 }
            if favorites.contains(n) { return 1 }
            return n.lowercased().hasPrefix(trimmed) ? 2 : 3
        }
        let ranked: [(name: String, rank: Int)] = names.map { (name: $0, rank: rank($0)) }
        let sorted = ranked.sorted { (l: (name: String, rank: Int), r: (name: String, rank: Int)) -> Bool in
            if l.rank != r.rank { return l.rank < r.rank }
            return l.name.localizedCaseInsensitiveCompare(r.name) == .orderedAscending
        }
        return sorted.map { item -> (String, Int) in (item.name, onShelf[item.name] ?? 0) }
    }

    private static let brandPreview = 8
    @State private var showsAllBrands = false

    private enum SearchRoute: Hashable { case brand(String) }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if showsResults {
                        activeFilters.padding(.top, 14)
                        if showsFilterPanel { filters.padding(.top, 16) }
                        results
                    } else { start }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top, spacing: 0) { searchBar }
        }
        // Экраны строятся только при переходе, а не для каждой строки результатов.
        .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
        .navigationDestination(for: SearchRoute.self) { route in
            switch route {
            case .brand(let name):
                ProductListView(title: name, products: products.filter { $0.brand == name && $0.state.isActive }, brand: name)
            }
        }
        .onChange(of: trimmed) { _, _ in showsAllBrands = false }
        .onAppear {
            if !ProcessInfo.processInfo.arguments.contains("-search-no-focus") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { focused = true }
            }
        }
    }

    // MARK: Поле

    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").accessibilityHidden(true)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
                TextField(L("Средство, бренд или тип"), text: $query)
                    .font(.app(size: 17))
                    .foregroundStyle(Color.bloomInk)
                    .submitLabel(.search)
                    .focused($focused)
                    .autocorrectionDisabled()
                    .onSubmit { remember(query) }
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 17)).foregroundStyle(Color.bloomChevron)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Очистить"))
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .bloomSurface(Capsule())
            .bloomCardShadow()
            Button(L("Отмена")) { dismiss() }
                .font(.app(size: 17, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(Color.bloomCanvas.opacity(0.94).ignoresSafeArea(edges: .top))
    }

    // MARK: Пустой запрос: недавние и фильтры

    private var start: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !recent.isEmpty { recentBlock }
            filters.padding(.top, recent.isEmpty ? 14 : 24)
        }
    }

    private var recentBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L("Недавние")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer()
                Button(L("Очистить")) { withAnimation(.snappy) { recentRaw = "" } }
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
                    .buttonStyle(.plain)
            }
            .padding(.top, 14)
            VStack(spacing: 0) {
                ForEach(Array(recent.enumerated()), id: \.element) { i, item in
                    if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 34) }
                    Button { query = item } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "clock.arrow.circlepath").accessibilityHidden(true)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Color.bloomChevron)
                                .frame(width: 22)
                            Text(item).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                            Spacer()
                            Image(systemName: "arrow.up.left").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.bloomChevron)
                        }
                        .frame(minHeight: 50)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
            .padding(.top, 10)
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Фильтры")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
            label(L("Раздел"))
            FlowChips(spacing: 8) {
                ForEach(SearchArea.allCases, id: \.self) { a in
                    filterChip(LD(a.rawValue), icon: nil, palette: a == .care ? .aqua : a == .makeup ? .lavender : .mint,
                               isOn: area == a) { area = area == a ? nil : a }
                }
            }
            label(L("Статус")).padding(.top, 4)
            FlowChips(spacing: 8) {
                ForEach(ShelfPhase.allCases, id: \.self) { p in
                    filterChip(p.title, icon: p.icon, palette: p.palette, isOn: phases.contains(p)) { toggle(&phases, p) }
                }
            }
            label(L("Значки")).padding(.top, 4)
            FlowChips(spacing: 8) {
                ForEach(ProductMark.allCases) { m in
                    filterChip(m.filterTitle, icon: m.icon(on: true), palette: m.palette, isOn: marks.contains(m),
                               tilted: false) { toggle(&marks, m) }
                }
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomMuted)
    }

    private func toggle<T: Hashable>(_ set: inout Set<T>, _ v: T) {
        if set.contains(v) { set.remove(v) } else { set.insert(v) }
    }

    /// Чип фильтра: выключен — белый с цветной иконкой, включён — пастельный своего цвета.
    private func filterChip(_ title: String, icon: String?, palette: MarkPalette, isOn: Bool, tilted: Bool = false,
                            action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.snappy) { action() }
        } label: {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon).accessibilityHidden(true)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.ink)
                        .rotationEffect(.degrees(tilted ? -38 : 0))
                }
                Text(title).font(.app(size: 15, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? palette.ink : Color.bloomInk)
                if isOn {
                    Image(systemName: "xmark").accessibilityHidden(true).font(.system(size: 10, weight: .bold)).foregroundStyle(palette.ink)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(isOn ? palette.soft : Color.bloomCard, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? Color.clear : Color.bloomCardLine, lineWidth: 1))
            .overlay { if isOn { Capsule().strokeBorder(palette.ink.opacity(0.3), lineWidth: 1) } }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Результаты

    @ViewBuilder private var activeFilters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Button { withAnimation(.snappy) { showsFilterPanel.toggle() } } label: {
                    Image(systemName: showsFilterPanel ? "xmark" : "line.3.horizontal.decrease")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(showsFilterPanel ? Color.bloomOnInk : Color.bloomInk)
                        .frame(width: 38, height: 38)
                        .background(showsFilterPanel ? Color.bloomInk : Color.bloomCard, in: Circle())
                        .overlay(Circle().strokeBorder(showsFilterPanel ? Color.clear : Color.bloomCardLine, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Фильтры"))
                // Включённые фильтры — первыми, чтобы их было видно сразу.
                ForEach(ShelfPhase.allCases.filter { phases.contains($0) }, id: \.self) { p in
                    filterChip(p.title, icon: p.icon, palette: p.palette, isOn: true) { phases.remove(p) }
                }
                ForEach(ProductMark.allCases.filter { marks.contains($0) }) { m in
                    filterChip(m.filterTitle, icon: m.icon(on: true), palette: m.palette, isOn: true,
                               tilted: false) { marks.remove(m) }
                }
                ForEach(SearchArea.allCases, id: \.self) { a in
                    if area == a || area == nil {
                        filterChip(LD(a.rawValue), icon: nil, palette: a == .care ? .aqua : a == .makeup ? .lavender : .mint,
                                   isOn: area == a) { area = area == a ? nil : a }
                    }
                }
            }
            .padding(.horizontal, 24)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -24)
    }

    @ViewBuilder private var results: some View {
        let found = productResults
        let foundBrands = brandResults
        if found.isEmpty && foundBrands.isEmpty {
            VStack(spacing: 12) {
                // Спун — для пустого результата.
                MoodOrb(mood: .day, size: 72)
                Text(L("Ничего не нашлось")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text(L("Попробуйте другое слово или снимите фильтр")).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 60)
        } else {
            if !found.isEmpty {
                sectionTitle(L("Средства"), count: found.count).padding(.top, 20)
                LazyVStack(spacing: 0) {
                    ForEach(Array(found.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                        NavigationLink(value: p) {
                            BloomProductLine(product: p)
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture().onEnded { remember(query) })
                        .productContextMenu(p)
                    }
                }
                .padding(.horizontal, 16)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .bloomCardShadow()
                .padding(.top, 10)
            }
            if !foundBrands.isEmpty {
                sectionTitle(L("Бренды"), count: foundBrands.count).padding(.top, 22)
                let shown = showsAllBrands ? foundBrands : Array(foundBrands.prefix(Self.brandPreview))
                LazyVStack(spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.0) { i, b in
                        if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 52) }
                        NavigationLink(value: SearchRoute.brand(b.0)) {
                        HStack(spacing: 12) {
                            Text(String(b.0.prefix(1)).uppercased())
                                .font(.app(size: 17, weight: .semibold))
                                .foregroundStyle(BloomTint.stable(for: b.0).ink)
                                .frame(width: 40, height: 40)
                                .background(BloomTint.stable(for: b.0).soft, in: Circle())
                            VStack(alignment: .leading, spacing: 1) {
                                Text(b.0).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                    .lineLimit(2).minimumScaleFactor(0.8)
                                Text(b.1 == 0 ? L("Нет на полке") : L("На полке: \(BloomFormat.products(b.1))"))
                                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.bloomChevron)
                        }
                        .frame(minHeight: 62)
                        .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture().onEnded { remember(query) })
                    }
                    if !showsAllBrands && foundBrands.count > Self.brandPreview {
                        Rectangle().fill(Color.bloomLine).frame(height: 1)
                        Button { withAnimation(.snappy) { showsAllBrands = true } } label: {
                            HStack {
                                Text(L("Показать все (\(foundBrands.count))"))
                                    .font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                Spacer()
                                Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.bloomChevron)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .bloomCardShadow()
                .padding(.top, 10)
            }
        }
    }

    private func sectionTitle(_ text: String, count: Int) -> some View {
        HStack(spacing: 6) {
            Text(text).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
            Text("\(count)").font(.app(size: 15, weight: .medium)).foregroundStyle(Color.bloomMuted)
        }
    }
}
