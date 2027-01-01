import SwiftUI
import SwiftData

// MARK: - Подборки
// На полке одна строка «Подборки» (вариант Б) → список подборок → экран подборки (раскладка В:
// обложка во всю ширину уходит под лист со скруглением, название на листе).
// Встроенная «Поездка» бесплатна, свои подборки входят в Pro. Чек-листа в подборке нет: это готовый список.

/// Только для снимков: `-screen collections|collection-light|collection-dark|cover-light|cover-dark`.
enum CollectionScreenArg {
    static let value: String? = R24Args.value("-screen")
    static var opensShelfTab: Bool {
        ["collections", "collection-light", "collection-dark", "cover-light", "cover-dark"].contains(value ?? "")
    }
    static var opensCoverPicker: Bool { value?.hasPrefix("cover-") == true }
    static var wantsDarkCover: Bool { value?.hasSuffix("-dark") == true }
}

// MARK: - Строка «Подборки» на полке

struct CollectionsShelfRow: View {
    let collections: [ProductCollection]

    /// «3 · Образ на Новый год через 9 дн»: число подборок и ближайшее событие, если оно есть.
    private var caption: String {
        let count = collections.count
        let upcoming = collections
            .filter { ($0.daysUntilEvent ?? -1) >= 0 }
            .min { ($0.daysUntilEvent ?? 0) < ($1.daysUntilEvent ?? 0) }
        if let upcoming, let chip = upcoming.eventChipText { return "\(count) · \(upcoming.name) \(chip)" }
        return "\(count) \(BloomFormat.plural(count, "подборка|подборки|подборок"))"
    }

    var body: some View {
        HStack(spacing: 12) {
            CollectionCoverStack(collections: collections)
            VStack(alignment: .leading, spacing: 2) {
                Text(L("Подборки")).font(.app(size: 16, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text(caption).font(.app(size: 12.5, weight: .medium)).foregroundStyle(Color.bloomMuted).lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
        }
        .padding(.horizontal, 16)
        .frame(height: 68)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Подборки, \(caption)"))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Список подборок

struct CollectionsListView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ProductCollection.createdAt) private var collections: [ProductCollection]
    @Query private var products: [Product]
    @State private var showNew = false
    @State private var showPro = false
    @State private var openedUID: String?

    private var active: [ProductCollection] { collections.filter { !$0.isArchived } }
    private var archived: [ProductCollection] { collections.filter(\.isArchived) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismiss() }
                    Spacer()
                }
                .padding(.top, 4)
                HStack(alignment: .center, spacing: 12) {
                    BloomTitle(title: L("Подборки"))
                    // Быстрый путь к новой подборке: кнопка внизу списка остаётся (решение 01.01).
                    RoundIconButton(systemName: "plus", label: ProAccess.isPro ? L("Создать подборку") : L("Создать подборку, функция Pro")) {
                        if ProAccess.isPro { showNew = true } else { showPro = true }
                    }
                }
                .padding(.top, 14)

                // r46: в списке те же крупные обложки, что и внутри подборки.
                // Не Lazy: «Новая подборка» под обложками должна быть доступна и за краем экрана (VoiceOver, тесты).
                VStack(spacing: 14) {
                    ForEach(active) { c in
                        NavigationLink(value: R24Route.collection(c.uid)) { card(c) }
                            .buttonStyle(.plain)
                    }
                    Button { if ProAccess.isPro { showNew = true } else { showPro = true } } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                .frame(width: 44, height: 44)
                                .background(Color.bloomPlate, in: Circle())
                            Text(L("Новая подборка")).font(.app(size: 16, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            Spacer(minLength: 8)
                            if !ProAccess.isPro { ProTag() }
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 68).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(ProAccess.isPro ? L("Новая подборка") : L("Новая подборка, функция Pro"))
                    .bloomSurface(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .bloomCardShadow()
                }
                .padding(.top, 18)

                if !archived.isEmpty {
                    Text(L("Завершённые")).font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomMuted)
                        .padding(.top, 24).padding(.bottom, 8).padding(.leading, 4)
                    VStack(spacing: 0) {
                        ForEach(Array(archived.enumerated()), id: \.element.uid) { i, c in
                            if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 78) }
                            NavigationLink(value: R24Route.collection(c.uid)) { row(c) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .bloomCardShadow()
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        .hidesBloomTabBar()
        .sheet(isPresented: $showNew) {
            // Новая подборка открывается сразу, как только закроется лист.
            CollectionEditSheet { created in
                let uid = created.uid
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { openedUID = uid }
            }
        }
        .sheet(isPresented: $showPro) { CollectionsProSheet() }
        .navigationDestination(item: $openedUID) { uid in
            if let c = collections.first(where: { $0.uid == uid }) { R24CollectionView(collection: c) }
        }
    }

    private func card(_ c: ProductCollection) -> some View {
        let caption = c.caption(count: c.products(from: products).count)
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            CollectionCoverImage(image: c.coverImage).frame(height: 176)
            VStack(alignment: .leading, spacing: 3) {
                Text(c.name).font(.app(size: 18, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(2)
                Text(caption).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.bloomCard)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.bloomCardLine, lineWidth: 1).allowsHitTesting(false))
        .bloomCardShadow()
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Подборка \(c.name), \(caption)"))
    }

    private func row(_ c: ProductCollection) -> some View {
        let caption = c.caption(count: c.products(from: products).count)
        return HStack(spacing: 12) {
            CollectionCoverThumb(collection: c)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.name).font(.app(size: 16, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(1)
                Text(caption).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
        }
        .frame(minHeight: 68).contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Подборка \(c.name), \(caption)"))
    }
}

// MARK: - Экран подборки (раскладка В)

private struct CollectionScrollOffset: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct R24CollectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allProducts: [Product]
    @Bindable var collection: ProductCollection
    @State private var confirmUngroup = false
    @State private var confirmClear = false
    @State private var showCover = false
    @State private var showEdit = false
    @State private var showAdd = false
    @State private var showPro = false
    /// Лист доехал до строки состояния: её цвет больше не зависит от обложки.
    @State private var sheetUnderStatusBar = false

    /// Высота обложки вместе со строкой состояния и место, с которого начинается лист.
    private static let coverHeight: CGFloat = 270
    private static let sheetTop: CGFloat = 236

    private var items: [Product] { collection.products(from: allProducts) }
    private var canEdit: Bool { collection.isBuiltIn || ProAccess.isPro }

    private static var statusBarHeight: CGFloat {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first { $0.isKeyWindow }?.safeAreaInsets.top ?? 54
    }

    /// Средства, у которых срок кончится раньше события.
    private var expiresBeforeEvent: [Product] {
        guard let event = collection.eventDate, (collection.daysUntilEvent ?? -1) >= 0 else { return [] }
        return items.filter { ($0.effectiveExpiry ?? .distantFuture) < event }
    }

    private var caption: String {
        var parts: [String] = []
        if let date = collection.eventDate { parts.append(BloomFormat.weekdayDate(date)) }
        parts.append(BloomFormat.products(items.count))
        if (collection.daysUntilEvent ?? 0) < 0 { parts.append(L("прошло")) }
        if collection.isArchived { parts.append(L("завершена")) }
        return parts.joined(separator: " · ")
    }

    /// Лаймовый чип «через N дн» показываем, только пока событие впереди.
    private var chip: String? {
        guard let days = collection.daysUntilEvent, days >= 0 else { return nil }
        return collection.eventChipText
    }

    /// «Разобрать» с плашкой «Отменить»: подборка возвращается с тем же составом, датой и обложкой.
    private func ungroup() {
        let context = modelContext
        let uid = collection.uid, name = collection.name, date = collection.eventDate, created = collection.createdAt
        let archived = collection.isArchived, cover = collection.coverID, photo = collection.customCoverData
        let uids = collection.productUIDs
        context.delete(collection)
        try? context.save()
        dismiss()
        UndoCenter.shared.offer(L("Подборка «\(Lifecycle.short(name))» разобрана")) {
            let restored = ProductCollection(name: name, eventDate: date, coverID: cover)
            restored.uid = uid
            restored.createdAt = created
            restored.isArchived = archived
            restored.customCoverData = photo
            restored.productUIDs = uids
            context.insert(restored)
            try? context.save()
        }
    }

    var body: some View {
        GeometryReader { outer in
            ScrollView {
                ZStack(alignment: .top) {
                    cover
                    VStack(spacing: 0) {
                        Color.clear.frame(height: Self.sheetTop)
                        sheet
                            .frame(maxWidth: .infinity, minHeight: max(outer.size.height + outer.safeAreaInsets.top + outer.safeAreaInsets.bottom - Self.sheetTop, 0), alignment: .top)
                            .background(Color.bloomCanvas, in: UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous))
                    }
                }
            }
            .coordinateSpace(name: "collection-scroll")
            .scrollIndicators(.hidden)
            .modifier(NoTopScrollEdgeEffect())
            .ignoresSafeArea(edges: .top)
            .onPreferenceChange(CollectionScrollOffset.self) { minY in
                let under = minY < -(Self.sheetTop - Self.statusBarHeight)
                if under != sheetUnderStatusBar { sheetUnderStatusBar = under }
            }
        }
        .background(Color.bloomCanvas.ignoresSafeArea())
        .overlay(alignment: .top) { if sheetUnderStatusBar { StatusBarScrim() } }
        // Панель навигации прозрачная и пустая, но остаётся на месте: по её цветовой схеме система
        // красит время и значки строки состояния (светлые на тёмной обложке, тёмные на светлой).
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { barButtons }
        .toolbarBackground(Color.clear, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(sheetUnderStatusBar ? nil : (collection.coverIsDark ? .dark : .light), for: .navigationBar)
        .hidesBloomTabBar()
        .sheet(isPresented: $showCover) { CoverPickerSheet(collection: collection) }
        .sheet(isPresented: $showEdit) { CollectionEditSheet(editing: collection) }
        .sheet(isPresented: $showAdd) { CollectionProductPicker(collection: collection) }
        .sheet(isPresented: $showPro) { CollectionsProSheet() }
        .confirmationDialog(L("Разобрать подборку?"), isPresented: $confirmUngroup, titleVisibility: .visible) {
            Button(L("Разобрать"), role: .destructive) {
                ungroup()
            }
        } message: {
            Text(L("Подборка исчезнет, все средства останутся на полке."))
        }
        .confirmationDialog(L("Очистить подборку?"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(L("Очистить"), role: .destructive) {
                withAnimation(.snappy) { collection.productUIDs = [] }
                try? modelContext.save()
            }
        } message: {
            Text(L("Подборка станет пустой, все средства останутся на полке."))
        }
        .onAppear {
            if CollectionScreenArg.opensCoverPicker {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { showCover = true }
            }
        }
    }

    // MARK: Обложка

    /// Обложка во всю ширину; при оттягивании вниз растягивается, чтобы сверху не появлялся фон.
    private var cover: some View {
        GeometryReader { geo in
            let minY = geo.frame(in: .named("collection-scroll")).minY
            let stretch = max(minY, 0)
            CollectionCoverImage(image: collection.coverImage)
                .frame(width: geo.size.width, height: Self.coverHeight + stretch)
                .offset(y: -stretch)
                .contentShape(Rectangle())
                .onTapGesture { showCover = true }
                .accessibilityElement()
                .accessibilityLabel(L("Обложка подборки"))
                .accessibilityHint(L("Открывает выбор обложки"))
                .accessibilityAddTraits(.isButton)
                .preference(key: CollectionScrollOffset.self, value: minY)
        }
        .frame(height: Self.coverHeight)
    }

    // MARK: Кнопки над обложкой

    @ToolbarContentBuilder private var barButtons: some ToolbarContent {
        if #available(iOS 26.0, *) {
            // Свои белые круги вместо системного стекла, чтобы не было двойной подложки.
            ToolbarItem(placement: .topBarLeading) { backButton }.sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) { moreMenu }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { backButton }
            ToolbarItem(placement: .topBarTrailing) { moreMenu }
        }
    }

    private var backButton: some View {
        Button { dismiss() } label: { CoverCircleLabel(systemName: "chevron.left") }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Назад"))
    }

    private var moreMenu: some View {
        Menu {
            if !collection.isArchived {
                Button(L("Добавить средства"), systemImage: "plus") { if canEdit { showAdd = true } else { showPro = true } }
            }
            Button(L("Обложка"), systemImage: "photo") { showCover = true }
            if !collection.isBuiltIn {
                Button(L("Название и дата"), systemImage: "pencil") { if canEdit { showEdit = true } else { showPro = true } }
            }
            Divider()
            if collection.isBuiltIn {
                if !collection.productUIDs.isEmpty {
                    Button(L("Очистить подборку"), systemImage: "xmark.circle", role: .destructive) { confirmClear = true }
                }
            } else {
                Button(collection.isArchived ? L("Вернуть в подборки") : L("Завершить"),
                       systemImage: collection.isArchived ? "arrow.uturn.backward" : "archivebox") {
                    collection.isArchived.toggle()
                    try? modelContext.save()
                    Haptics.soft()
                    if collection.isArchived { dismiss() }
                }
                Button(L("Разобрать подборку"), systemImage: "square.stack.3d.down.right", role: .destructive) { confirmUngroup = true }
            }
        } label: { CoverCircleLabel(systemName: "ellipsis") }
        .accessibilityLabel(L("Ещё: добавить средства, обложка, завершить"))
    }

    // MARK: Лист

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(collection.name)
                    .font(.display(size: 30))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 8) {
                    Text(caption).font(.app(size: 13.5, weight: .medium)).foregroundStyle(Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    if let chip {
                        Text(chip).font(.app(size: 13.5, weight: .semibold))
                            .foregroundStyle(Color.bloomAccentText)
                            .padding(.horizontal, 11).frame(height: 28)
                            .background(Color.bloomAccent, in: Capsule())
                    }
                }
                .frame(minHeight: 28)
            }
            .padding(.horizontal, 2)

            if let late = expiresBeforeEvent.first {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.circle.fill").accessibilityHidden(true).font(.system(size: 17))
                    Text(expiresBeforeEvent.count == 1
                         ? L("У «\(late.displayName)» срок закончится раньше события")
                         : L("У \(expiresBeforeEvent.count) \(BloomFormat.plural(expiresBeforeEvent.count, "средства|средств|средств")) срок закончится раньше события"))
                        .font(.app(size: 14, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Color.bloomAccentText)
                .padding(14)
                // Предупреждение: днём светлое золото, ночью прежний лайм.
                .background(Color(light: 0xF5EBC8, dark: DarkTheme.limeHex), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.top, 14)
            }

            if items.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("В подборке пока пусто")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text(L("Добавьте средства с полки. Они останутся на своих местах, подборка только собирает их вместе."))
                        .font(.app(size: 14)).foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .bloomCardShadow()
                .padding(.top, 16)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(items, id: \.uid) { p in
                        NavigationLink(value: R24Route.product(p.uid)) { ProductTile(product: p, footer: .none, showsFavorite: false) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(L("Убрать из подборки"), systemImage: "minus.circle") {
                                    withAnimation(.snappy) { collection.remove(p.uid) }
                                    try? modelContext.save()
                                }
                            }
                    }
                }
                .padding(.top, 16)
            }

            if !collection.isArchived {
                Button { if canEdit { showAdd = true } else { showPro = true } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").accessibilityHidden(true).font(.system(size: 15, weight: .semibold))
                        Text(L("Добавить средства")).font(.app(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(Color.bloomInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 12)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 40)
    }
}

/// iOS 26+: система размывает содержимое под панелью навигации; на обложке это не нужно.
private struct NoTopScrollEdgeEffect: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectHidden(true, for: .top)
        } else {
            content
        }
    }
}

/// Белая круглая кнопка поверх обложки. Цвета постоянные: обложка может быть и светлой, и тёмной в любой теме.
struct CoverCircleLabel: View {
    var systemName: String
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(Color(hex: 0x16141C))
            .frame(width: 44, height: 44)
            .background(Color.white, in: Circle())
            .shadow(color: Color(hex: 0x142828, opacity: 0.08), radius: 3, y: 1)
            .contentShape(Circle())
    }
}

// MARK: - Добавить средства в подборку

/// Выбор средств с полки для подборки. Отметки здесь означают «в подборке», это не чек-лист сборов.
struct CollectionProductPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.name) private var products: [Product]
    @Bindable var collection: ProductCollection
    @State private var chosen: Set<String> = []
    @State private var didLoad = false

    private var shelf: [Product] { products.filter(\.isOnShelf) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BloomSheetHeader(title: L("Добавить средства"), onCancel: { dismiss() }) { apply() }
                if shelf.isEmpty {
                    Text(L("На полке пока нет средств. Добавьте первое кнопкой «+»."))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(shelf.enumerated()), id: \.element.uid) { i, p in
                            if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 98) }
                            Button {
                                if chosen.contains(p.uid) { chosen.remove(p.uid) } else { chosen.insert(p.uid) }
                                Haptics.selection()
                            } label: {
                                R24ProductRow(product: p, selecting: true, isSelected: chosen.contains(p.uid))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(chosen.contains(p.uid) ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 12)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(BloomBackground())
        .presentationCornerRadius(32)
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            chosen = Set(collection.productUIDs)
        }
    }

    private func apply() {
        // Порядок прежних средств сохраняем, новые дописываем в конец.
        var result = collection.productUIDs.filter { chosen.contains($0) || !shelf.map(\.uid).contains($0) }
        for p in shelf where chosen.contains(p.uid) && !result.contains(p.uid) { result.append(p.uid) }
        collection.productUIDs = result
        try? modelContext.save()
        dismiss()
    }
}

// MARK: - Новая подборка и «Название и дата»

/// Создание подборки (название и дата по желанию) или правка названия и даты существующей.
struct CollectionEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var collections: [ProductCollection]
    var editing: ProductCollection?
    /// Средства, которые сразу попадут в новую подборку.
    var productUIDs: [String] = []
    var onCreated: (ProductCollection) -> Void = { _ in }

    @State private var name: String
    @State private var hasDate: Bool
    @State private var date: Date
    /// Обложка новой подборки; пока не выбрана, берётся следующая светлая по кругу.
    @State private var pickedCoverID: String?
    @FocusState private var nameFocused: Bool

    private var coverID: String { pickedCoverID ?? CollectionCover.next(existingCount: collections.count).id }

    private static let presets = [L("Отпуск"), L("Праздник"), L("Съёмка"), L("Посылка от бренда")]

    init(editing: ProductCollection? = nil, productUIDs: [String] = [], onCreated: @escaping (ProductCollection) -> Void = { _ in }) {
        self.editing = editing
        self.productUIDs = productUIDs
        self.onCreated = onCreated
        _name = State(initialValue: editing?.name ?? "")
        _hasDate = State(initialValue: editing?.eventDate != nil)
        _date = State(initialValue: editing?.eventDate ?? Calendar.current.date(byAdding: .day, value: 9, to: .now) ?? .now)
    }

    private var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TextField(L("Название, например «Поездка в Сочи»"), text: $name)
                        .focused($nameFocused)
                        .font(.app(size: 17))
                        .padding(.horizontal, 16).frame(height: 54)
                        .bloomSurface(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    if editing == nil {
                        // Заготовки подборок: события, к которым собирают.
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(Self.presets, id: \.self) { t in
                                    BloomChip(title: t, isOn: name == t) { name = t }
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                        .scrollIndicators(.hidden)
                        .padding(.horizontal, -20)
                    }

                    if editing == nil { coverRow }

                    VStack(spacing: 0) {
                        Toggle(isOn: $hasDate.animation(.snappy)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L("Дата события")).font(.app(size: 16, weight: .medium)).foregroundStyle(Color.bloomInk)
                                Text(L("По желанию. Подскажем, если срок средства закончится раньше"))
                                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(minHeight: 64)
                        if hasDate {
                            Rectangle().fill(Color.bloomLine).frame(height: 1)
                            DatePicker(L("Когда"), selection: $date, displayedComponents: .date)
                                .font(.app(size: 16)).frame(height: 52)
                        }
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    if editing == nil {
                        // Подсказка: подборка и значок решают разные задачи.
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "tag").accessibilityHidden(true).font(.system(size: 15, weight: .medium)).foregroundStyle(Color.bloomInk)
                                .frame(width: 34, height: 34).background(Color.bloomPlate, in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(L("Хотите просто пометить средство?")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                Text(L("Для этого есть значки: «Для сухой кожи», «Пробник». Значок остаётся у средства, пока вы его не снимете"))
                                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.bloomCard.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
            .background(Color.bloomCanvas)
            .safeAreaInset(edge: .bottom) {
                Button(action: save) {
                    Text(editing == nil ? L("Создать") : L("Сохранить")).font(.app(size: 17, weight: .semibold))
                }
                .buttonStyle(BloomPrimaryButtonStyle())
                .disabled(cleanName.isEmpty)
                .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8)
                .background(Color.bloomCanvas.ignoresSafeArea(edges: .bottom))
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(editing == nil ? L("Новая подборка") : L("Название и дата")).font(.app(size: 17, weight: .semibold))
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(Color.bloomInk) }
                        .accessibilityLabel(L("Закрыть"))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        // Новая подборка начинается с названия: клавиатура открывается сразу, как лист встал на место (R15-14).
        .task {
            guard editing == nil else { return }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            nameFocused = true
        }
    }

    /// Обложку выбирают сразу при создании: лента из всех готовых, сначала светлые.
    private var coverRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Обложка")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(CollectionCover.all) { cover in
                            let selected = coverID == cover.id
                            Button {
                                Haptics.selection()
                                withAnimation(.snappy) { pickedCoverID = cover.id }
                            } label: {
                                CollectionCoverImage(image: cover.image)
                                    .frame(width: 104, height: 70)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .padding(5)
                                    .overlay {
                                        if selected {
                                            RoundedRectangle(cornerRadius: 23, style: .continuous).strokeBorder(Color.bloomInk, lineWidth: 2)
                                        }
                                    }
                                    .padding(-5)
                            }
                            .buttonStyle(.plain)
                            .id(cover.id)
                            .accessibilityLabel(L("Обложка «\(cover.title)»"))
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 6)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -20)
                .onAppear { proxy.scrollTo(coverID, anchor: .center) }
            }
            Text(L("Своё фото можно поставить позже, в самой подборке"))
                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
        }
    }

    private func save() {
        guard !cleanName.isEmpty else { return }
        if let editing {
            editing.name = cleanName
            editing.eventDate = hasDate ? date : nil
        } else {
            let created = ProductCollection(name: cleanName, eventDate: hasDate ? date : nil,
                                            coverID: coverID)
            created.add(productUIDs)
            modelContext.insert(created)
            onCreated(created)
        }
        try? modelContext.save()
        Haptics.soft()
        dismiss()
    }
}

// MARK: - «В подборку»

/// «В подборку»: из карточки (одно средство, отмечены подборки, где оно уже лежит)
/// или после выбора долгим нажатием на полке (несколько средств добавляются в отмеченные подборки).
struct R24AddToCollectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ProductCollection.createdAt) private var collections: [ProductCollection]
    @Query private var products: [Product]
    let productUIDs: [String]
    var onDone: () -> Void = {}
    @State private var showNew = false
    @State private var showPro = false
    @State private var chosen: Set<String> = []
    @State private var didLoad = false

    private var active: [ProductCollection] { collections.filter { !$0.isArchived } }
    private var single: Bool { productUIDs.count == 1 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(single
                         ? (products.first { $0.uid == productUIDs[0] }?.displayName ?? "")
                         : L("Выбрано: \(BloomFormat.products(productUIDs.count))"))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    VStack(spacing: 0) {
                        ForEach(active) { c in
                            let on = chosen.contains(c.uid)
                            // Свои подборки входят в Pro; встроенная «Поездка» доступна всем.
                            let locked = !c.isBuiltIn && !ProAccess.isPro
                            Button {
                                if locked { showPro = true; return }
                                if on { chosen.remove(c.uid) } else { chosen.insert(c.uid) }
                                Haptics.selection()
                            } label: {
                                HStack(spacing: 12) {
                                    CollectionCoverThumb(collection: c)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(c.name).font(.app(size: 16, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(1)
                                        Text(c.caption(count: c.products(from: products).count))
                                            .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                                    }
                                    Spacer(minLength: 8)
                                    if locked {
                                        ProTag()
                                    } else {
                                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22))
                                            .foregroundStyle(on ? Color.bloomInk : Color.bloomChevron)
                                    }
                                }
                                .frame(minHeight: 68).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L("Подборка \(c.name)"))
                            .accessibilityAddTraits(on ? .isSelected : [])
                            Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 78)
                        }
                        Button { if ProAccess.isPro { showNew = true } else { showPro = true } } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                    .frame(width: 66, height: 44)
                                    .background(Color.bloomPlate, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                Text(L("Новая подборка")).font(.app(size: 16, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                Spacer(minLength: 8)
                                if !ProAccess.isPro { ProTag() }
                            }
                            .frame(minHeight: 68).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(ProAccess.isPro ? L("Новая подборка") : L("Новая подборка, функция Pro"))
                    }
                    .padding(.horizontal, 12)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .background(Color.bloomCanvas)
            .safeAreaInset(edge: .bottom) {
                Button(action: apply) {
                    Text(L("Готово")).font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(Color.bloomOnAction)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Color.bloomAction, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8)
                .background(Color.bloomCanvas.ignoresSafeArea(edges: .bottom))
            }
            .toolbar {
                ToolbarItem(placement: .principal) { Text(L("В подборку")).font(.app(size: 17, weight: .semibold)) }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showNew) {
                // Новая подборка сразу получает выбранные средства и отмечается в списке.
                CollectionEditSheet(productUIDs: productUIDs) { chosen.insert($0.uid) }
            }
            .sheet(isPresented: $showPro) { CollectionsProSheet() }
            .onAppear {
                guard !didLoad else { return }
                didLoad = true
                // Одно средство: отмечены подборки, где оно уже лежит.
                if single { chosen = Set(active.filter { $0.productUIDs.contains(productUIDs[0]) }.map(\.uid)) }
            }
        }
    }

    private func apply() {
        for c in active {
            if c.isBuiltIn || ProAccess.isPro {
                if chosen.contains(c.uid) {
                    c.add(productUIDs)
                } else if single {
                    c.remove(productUIDs[0])
                }
            }
        }
        try? modelContext.save()
        Haptics.soft()
        onDone()
        dismiss()
    }
}

// MARK: - Подборки и Pro

/// Бесплатная версия: свои подборки входят в Pro. Показываем, что это, и ведём на экран Pro.
struct CollectionsProSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showsPro = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .frame(width: 44, height: 44).bloomSurface(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Закрыть"))
            }
            HStack(spacing: 10) {
                ForEach(["periwinkle-serum", "dark-glass-flower"], id: \.self) { id in
                    CollectionCoverImage(image: CollectionCover.find(id).image)
                        .frame(height: 104)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
            }
            HStack(spacing: 8) {
                Text(L("Подборки")).font(.display(size: 30)).foregroundStyle(Color.bloomInk)
                R24ProChip()
            }
            .padding(.top, 6)
            VStack(alignment: .leading, spacing: 12) {
                point("square.stack.3d.up", L("Собирайте средства под событие: поездку, образ, спа-вечер"))
                point("list.bullet", L("Готовый список того, что нужно к образу или в дорогу"))
                point("calendar.badge.clock", L("Дата события и подсказка, если срок закончится раньше"))
                point("archivebox", L("После события завершите подборку, средства останутся на полке"))
            }
            Spacer()
            Button { showsPro = true } label: {
                Text(L("Подробнее о Pro")).font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomOnAction)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Color.bloomAction, in: Capsule())
            }
            .buttonStyle(.plain)
            Text(L("«Поездка» остаётся бесплатной")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Color.bloomCanvas.ignoresSafeArea())
        .sheet(isPresented: $showsPro) { ProInfoView() }
        .onChange(of: ProAccess.isPro) { _, pro in if pro { dismiss() } }
    }

    private func point(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            SoftIcon(systemName: icon, tint: .lavender, size: 32)
            Text(text).font(.app(size: 15)).foregroundStyle(Color.bloomInk).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
        }
    }
}

// MARK: - Свой значок (Pro, до 10)

/// Значок — признак конкретного средства («какое оно для меня?»): без даты и своего экрана.
struct R24NewBadgeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var badges: [CustomBadge]
    @State private var name = ""
    @State private var icon = "leaf"
    @State private var showsPro = false
    private let presets: [(String, String)] = [(L("Для сухой кожи"), "drop"), (L("Веган"), "leaf"), (L("Не подошло"), "hand.thumbsdown"), (L("Пробник"), "testtube.2")]
    private let icons = ["leaf", "drop", "sun.max", "moon", "hand.thumbsdown", "testtube.2", "sparkles", "heart", "star", "flame", "snowflake", "tag"]
    static let limit = 10

    private var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var limitReached: Bool { badges.count >= Self.limit }
    private var canCreate: Bool { !cleanName.isEmpty && !limitReached }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Предпросмотр: так значок будет выглядеть в строке и в карточке.
                    HStack(spacing: 12) {
                        ProductThumb(product: nil, size: CGSize(width: 44, height: 44), radius: 12)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Hydrating Serum").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            HStack(spacing: 6) {
                                Text("CeraVe").font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                                R24BadgeChip(model: .init(title: cleanName.isEmpty ? L("Значок") : cleanName, icon: icon,
                                                          tint: BloomTint.stable(for: cleanName.isEmpty ? L("Значок") : cleanName)))
                            }
                        }
                        Spacer()
                    }
                    .padding(14)
                    .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    TextField(L("Название значка"), text: $name)
                        .font(.app(size: 17))
                        .padding(.horizontal, 16).frame(height: 54)
                        .bloomSurface(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    Text(L("Заготовки")).font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomMuted).padding(.leading, 4)
                    R24Flow(spacing: 8) {
                        ForEach(presets, id: \.0) { title, symbol in
                            let tint = BloomTint.stable(for: title)
                            Button { name = title; icon = symbol } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: symbol).accessibilityHidden(true).font(.system(size: 12, weight: .semibold))
                                    Text(title).font(.app(size: 14, weight: .medium))
                                }
                                .foregroundStyle(tint.ink)
                                .padding(.horizontal, 13).frame(height: 36)
                                .background(tint.soft, in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.bloomInk, lineWidth: name == title ? 1.5 : 0))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(L("Значок")).font(.app(size: 13, weight: .semibold)).foregroundStyle(Color.bloomMuted).padding(.leading, 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(icons, id: \.self) { s in
                            Button { icon = s } label: {
                                Image(systemName: s).font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(icon == s ? Color.bloomOnInk : Color.bloomInk)
                                    .frame(width: 46, height: 46)
                                    .background(icon == s ? Color.bloomInk : Color.bloomCard, in: Circle())
                                    .overlay(Circle().strokeBorder(icon == s ? Color.clear : Color.bloomCardLine, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(icon == s ? .isSelected : [])
                        }
                    }

                    // Подсказка: значок и подборка решают разные задачи.
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "square.stack.3d.up").accessibilityHidden(true).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.bloomInk)
                            .frame(width: 34, height: 34).background(Color.bloomPlate, in: Circle())
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L("Собираете набор к событию?")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            Text(L("Для этого есть подборки: выделите средства на полке, а после события завершите подборку одним нажатием"))
                                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.bloomCard.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                    HStack(spacing: 6) {
                        Text(L("Свои значки: \(badges.count) из \(Self.limit)")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        R24ProChip()
                    }
                    .padding(.leading, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 100)
            }
            .background(Color.bloomCanvas)
            .safeAreaInset(edge: .bottom) {
                Button(action: create) {
                    Text(L("Создать значок")).font(.app(size: 17, weight: .semibold))
                        .foregroundStyle(Color.bloomOnAction)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Color.bloomAction, in: Capsule())
                }
                .buttonStyle(.plain)
                .opacity(canCreate ? 1 : 0.4)
                .disabled(!canCreate)
                .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8)
                .background(Color.bloomCanvas.ignoresSafeArea(edges: .bottom))
            }
            .toolbar {
                ToolbarItem(placement: .principal) { Text(L("Новый значок")).font(.app(size: 17, weight: .semibold)) }
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(Color.bloomInk) }
                        .accessibilityLabel(L("Закрыть"))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showsPro) { ProInfoView() }
        }
    }

    private func create() {
        guard canCreate else { return }
        guard ProAccess.isPro else { showsPro = true; return }
        modelContext.insert(CustomBadge(title: cleanName, systemImage: icon))
        try? modelContext.save()
        Haptics.soft()
        dismiss()
    }
}
