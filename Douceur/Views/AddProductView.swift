import SwiftUI
import SwiftData
import PhotosUI

/// Добавление средства в два шага (макеты 05-Shelf2 и 06-AddDetails2):
/// 1) куда положить и какой это тип, 2) название, бренд и сроки.
/// Остальные поля старой формы лежат в «Ещё детали» на втором шаге.
struct AddProductView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var brands: [Brand]
    @Query private var products: [Product]
    @Query private var shipments: [BrandShipment]
    @Query private var customCategories: [CustomCategory]

    @State private var name = ""
    @State private var brand: String
    @State private var category: ProductCategory?
    @State private var customCategoryID: String
    @State private var state: ProductState = .closed
    @State private var storageLocation = ""
    @State private var comment = ""
    @State private var purchaseDate: Date?
    @State private var openingDate: Date?
    @State private var expiryDate: Date?
    @State private var paoMonths = 0
    @State private var isFavorite = false
    @State private var isBrandGift = false
    @State private var needsReview = false
    @State private var isDisliked = false
    @State private var isTravel = false
    @State private var selectedShipmentID: PersistentIdentifier?
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?

    // Шаги и выбор раздела
    @State private var step: Int
    @State private var kind: AddKind
    @State private var area: BeautyArea
    @State private var editingDate: DateRow?
    @State private var showsMoreDetails = false
    /// Бренд, выбранный из подсказок или подтверждённый как свой: подсказки для него не показываем.
    @State private var confirmedBrand: String
    @FocusState private var focus: Field?

    private enum AddKind: Hashable { case care, makeup, travel }
    private enum Field: Hashable { case name, brand }
    private enum DateRow: Hashable { case opened, expiry }

    init(prefilledBrand: String = "", prefilledCategory: ProductCategory? = nil, prefilledCustomCategoryID: String = "") {
        _customCategoryID = State(initialValue: prefilledCustomCategoryID)
        _brand = State(initialValue: prefilledBrand)
        _confirmedBrand = State(initialValue: prefilledBrand)
        _category = State(initialValue: prefilledCategory)
        let hasPrefill = prefilledCategory != nil || !prefilledCustomCategoryID.isEmpty
        _step = State(initialValue: hasPrefill ? 2 : 1)
        _kind = State(initialValue: prefilledCategory?.group == .makeup ? .makeup : .care)
        _area = State(initialValue: prefilledCategory?.area ?? .face)
    }

    var body: some View {
        ZStack {
            BloomBackground()
            if step == 1 {
                stepOne.transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .leading)))
            } else {
                stepTwo.transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .trailing)))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: syncSectionFromCustomCategory)
        .onChange(of: photoItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self) {
                    photoData = data
                }
            }
        }
        .onChange(of: state) { _, newState in
            if newState.impliesOpened {
                if openingDate == nil { openingDate = .now }
            } else if newState == .closed || newState == .awaitingTesting {
                openingDate = nil
            }
        }
        .onChange(of: openingDate) { _, date in
            if date != nil {
                if state != .testing && state != .permanentCare { state = .open }
            } else if state.impliesOpened {
                state = .closed
            }
        }
    }

    // MARK: - Шаг 1

    private var stepOne: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                topBar(leading: "xmark", leadingLabel: "Закрыть") { dismiss() } trailing: {
                    NavigationLink {
                        CategoryPickerView(selection: $category, customCategoryID: $customCategoryID)
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .frame(width: 44, height: 44)
                            .background(Color.white, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Все категории и свои разделы")
                }

                BloomTitle(title: "Что это за средство?")
                    .padding(.top, 4)

                BloomSegmented(options: [(AddKind.care, "Уход"), (.makeup, "Косметичка"), (.travel, "Путешествия")],
                               selection: $kind)

                HStack(spacing: 8) {
                    ForEach([BeautyArea.face, .hair, .body]) { item in
                        BloomChip(title: item.title, isOn: area == item) {
                            withAnimation(.snappy) { area = item }
                        }
                    }
                }

                typeGrid

                if let outside = selectionOutsideGrid {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.bloomInk)
                        Text("Выбрано: \(outside)")
                            .font(.app(size: 13, weight: .medium))
                            .foregroundStyle(Color.bloomInk)
                    }
                    .padding(.horizontal, 4)
                }

                scanRow
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            bottomAction(title: "Дальше", showsArrow: true, isEnabled: true) {
                goTo(step: 2)
            }
        }
    }

    private var currentSection: ShelfSection {
        ShelfSection(group: kind == .makeup ? .makeup : .care, area: area)
    }

    /// Типы раздела: сначала основные, затем свои категории, в конце «Другое».
    private var gridCategories: [ProductCategory] {
        let order: [ProductCategory] = [.serum, .cream, .spf, .toner, .mask, .cleanser, .faceScrub, .eyeCream, .faceOil]
        let base = currentSection.categories.sorted { a, b in
            (order.firstIndex(of: a) ?? Int.max) < (order.firstIndex(of: b) ?? Int.max)
        }
        return base
    }

    private var gridCustom: [CustomCategory] {
        customCategories.filter { $0.sectionKey == currentSection.id }
    }

    private var selectionOutsideGrid: String? {
        if !customCategoryID.isEmpty {
            guard !gridCustom.contains(where: { $0.id == customCategoryID }) else { return nil }
            return customCategories.first { $0.id == customCategoryID }?.title
        }
        if let category, category != .other, !gridCategories.contains(category) { return category.title }
        return nil
    }

    private var typeGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)
        let tints: [BloomTint] = [.lavender, .pink, .peach, .mint, .violet, .blue]
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Array(gridCategories.enumerated()), id: \.element) { index, item in
                typeTile(title: item.title, icon: item.systemImage, tint: tints[index % tints.count],
                         isOn: customCategoryID.isEmpty && category == item) {
                    category = item
                    customCategoryID = ""
                }
            }
            ForEach(gridCustom) { custom in
                typeTile(title: custom.title, icon: "folder", tint: .lavender, isOn: customCategoryID == custom.id) {
                    category = nil
                    customCategoryID = custom.id
                }
            }
            typeTile(title: ProductCategory.other.title, icon: "plus", tint: .mint,
                     isOn: customCategoryID.isEmpty && category == .other) {
                category = .other
                customCategoryID = ""
            }
        }
    }

    private func typeTile(title: String, icon: String, tint: BloomTint, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 8) {
                SoftIcon(systemName: icon, tint: tint, size: 40)
                // Две строки всегда: плитки одной высоты, длинные подписи не обрезаются.
                Text(title)
                    .font(.app(size: 13, weight: isOn ? .semibold : .medium))
                    .foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, minHeight: 34, maxHeight: 34, alignment: .top)
            }
            .padding(.horizontal, 6)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 104, alignment: .top)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(isOn ? Color.bloomInk : .clear, lineWidth: 1.5)
            }
            .overlay(alignment: .topTrailing) {
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(Color.bloomInk, in: Circle())
                        .padding(8)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Сканера нет — честно предлагаем сфотографировать этикетку: фото сохранится в карточке.
    private var scanRow: some View {
        PhotosPicker(selection: $photoItem, matching: .images) {
            HStack(spacing: 14) {
                photoSquare(size: 44, radius: 14)
                Text(photoData == nil ? "Сфотографировать упаковку" : "Фото упаковки добавлено")
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomChevron)
            }
            .padding(14)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    // MARK: - Шаг 2

    private var stepTwo: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                topBar(leading: "chevron.left", leadingLabel: "Назад к типу") { goTo(step: 1) } trailing: {
                    Color.clear.frame(width: 44, height: 44)
                }

                BloomTitle(title: "Как оно называется?")
                    .padding(.top, 4)

                HStack(spacing: 12) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        photoSquare(size: 52, radius: 20)
                            .frame(width: 52, height: 52)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(photoData == nil ? "Добавить фото" : "Изменить фото")
                    typeChip
                }

                fieldLabel("Название")
                bloomTextField("Например, Noni Energy Ampoule", text: $name, field: .name)
                    .submitLabel(.next)
                    .onSubmit { focus = .brand }

                fieldLabel("Бренд").padding(.top, 4)
                VStack(spacing: 8) {
                    bloomTextField("Начните вводить", text: $brand, field: .brand)
                        .submitLabel(.done)
                        .onSubmit { confirmedBrand = brand; focus = nil }
                    if showsBrandSuggestions { brandSuggestions }
                }

                fieldLabel("Срок после вскрытия").padding(.top, 4)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach([6, 12, 24], id: \.self) { months in
                            BloomChip(title: "\(months) мес", isOn: paoMonths == months) { paoMonths = months }
                        }
                        BloomChip(title: "Не знаю", isOn: paoMonths == 0) { paoMonths = 0 }
                        if ![0, 6, 12, 24].contains(paoMonths) {
                            BloomChip(title: "\(paoMonths) мес", isOn: true)
                        }
                    }
                }
                .scrollIndicators(.hidden)

                datesCard
                moreDetails
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            bottomAction(title: "Сохранить на полку", showsArrow: false,
                         isEnabled: !trimmedName.isEmpty, action: save)
        }
    }

    private var typeChip: some View {
        Button { goTo(step: 1) } label: {
            HStack(spacing: 12) {
                SoftIcon(systemName: selectedIcon, tint: .lavender, size: 40)
                Text(selectedTypeTitle)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                Text(hasSelection ? "Изменить" : "Выбрать")
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Тип: \(selectedTypeTitle). Изменить")
    }

    private var hasSelection: Bool { category != nil || !customCategoryID.isEmpty }

    private var selectedIcon: String {
        if !customCategoryID.isEmpty { return "folder" }
        return category?.systemImage ?? "square.grid.2x2"
    }

    private var selectedTypeTitle: String {
        var parts: [String] = []
        if let custom = customCategories.first(where: { $0.id == customCategoryID }) {
            parts.append(custom.title)
        } else if let category {
            parts.append(category.title)
            if let area = category.area { parts.append(area.title.lowercased()) }
        } else {
            parts.append("Тип не выбран")
        }
        if isTravel { parts.append("в путешествия") }
        return parts.joined(separator: " · ")
    }

    // MARK: Бренд с подсказками

    private var trimmedBrand: String { brand.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var showsBrandSuggestions: Bool {
        focus == .brand && !trimmedBrand.isEmpty && brand != confirmedBrand
    }

    private var matchingBrands: [Brand] {
        let query = Brand.key(for: trimmedBrand)
        guard !query.isEmpty else { return [] }
        let hits = brands.filter { $0.key.contains(query) }
        return hits.sorted { a, b in
            let ap = a.key.hasPrefix(query), bp = b.key.hasPrefix(query)
            if ap != bp { return ap }
            let ac = productCount(for: a), bc = productCount(for: b)
            if ac != bc { return ac > bc }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        .prefix(4).map { $0 }
    }

    private func productCount(for brand: Brand) -> Int {
        products.reduce(0) { $0 + (Brand.key(for: $1.brand) == brand.key ? 1 : 0) }
    }

    private var brandSuggestions: some View {
        let hits = matchingBrands
        let hasExact = hits.contains { $0.key == Brand.key(for: trimmedBrand) }
        return VStack(spacing: 0) {
            ForEach(Array(hits.enumerated()), id: \.element.key) { index, item in
                Button {
                    brand = item.name
                    confirmedBrand = item.name
                    focus = nil
                } label: {
                    HStack {
                        highlighted(item.name)
                        Spacer(minLength: 8)
                        let count = productCount(for: item)
                        if count > 0 {
                            Text("\(count)")
                                .font(.app(size: 15))
                                .foregroundStyle(Color.bloomMuted)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < hits.count - 1 || !hasExact { Divider().overlay(Color.bloomLine) }
            }
            if !hasExact {
                Button {
                    confirmedBrand = brand
                    focus = nil
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").font(.system(size: 14, weight: .semibold))
                        Text("Добавить свой бренд «\(trimmedBrand)»")
                            .font(.app(size: 15, weight: .semibold))
                            .lineLimit(1)
                        Spacer()
                    }
                    .foregroundStyle(Color.bloomInk)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Совпадение с запросом — жирным, как в макете.
    private func highlighted(_ title: String) -> Text {
        let query = trimmedBrand
        guard let range = title.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) else {
            return Text(title).font(.app(size: 17)).foregroundColor(Color.bloomInk)
        }
        return Text(title[..<range.lowerBound]).font(.app(size: 17)).foregroundColor(Color.bloomInk)
            + Text(title[range]).font(.app(size: 17, weight: .semibold)).foregroundColor(Color.bloomInk)
            + Text(title[range.upperBound...]).font(.app(size: 17)).foregroundColor(Color.bloomInk)
    }

    // MARK: Даты

    private var datesCard: some View {
        VStack(spacing: 0) {
            dateRow(.opened, title: "Вскрыто", subtitle: openedSubtitle)
            if editingDate == .opened {
                dateEditor(date: $openingDate, clearTitle: "Не вскрыто")
            }
            Divider().overlay(Color.bloomLine)
            dateRow(.expiry, title: "Годен до", subtitle: expirySubtitle)
            if editingDate == .expiry {
                dateEditor(date: $expiryDate, clearTitle: "Не указывать")
            }
        }
        .padding(.horizontal, 16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var openedSubtitle: String {
        guard let openingDate else { return "Не вскрыто" }
        let date = BloomFormat.dayMonth(openingDate)
        return Calendar.current.isDateInToday(openingDate) ? "сегодня, \(date)" : date
    }

    private var expirySubtitle: String {
        guard let expiryDate else { return "Необязательно" }
        let f = DateFormatter(); f.locale = Locale(identifier: "ru_RU"); f.dateFormat = "d MMMM yyyy"
        return f.string(from: expiryDate)
    }

    private func dateRow(_ row: DateRow, title: String, subtitle: String) -> some View {
        Button {
            withAnimation(.snappy) {
                if editingDate == row {
                    editingDate = nil
                } else {
                    editingDate = row
                    if row == .opened, openingDate == nil { openingDate = .now }
                }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text(subtitle).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomChevron)
                    .rotationEffect(.degrees(editingDate == row ? 90 : 0))
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func dateEditor(date: Binding<Date?>, clearTitle: String) -> some View {
        HStack {
            DatePicker("Дата",
                       selection: Binding(get: { date.wrappedValue ?? .now }, set: { date.wrappedValue = $0 }),
                       displayedComponents: .date)
                .labelsHidden()
                .tint(Color.bloomInk)
                .environment(\.locale, Locale(identifier: "ru_RU"))
            Spacer()
            Button {
                withAnimation(.snappy) {
                    date.wrappedValue = nil
                    editingDate = nil
                }
            } label: {
                Text(clearTitle)
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Color.bloomCanvas, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, 12)
    }

    // MARK: Ещё детали (поля старой формы)

    private var moreDetails: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { showsMoreDetails.toggle() }
            } label: {
                HStack {
                    Text("Ещё детали").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.bloomChevron)
                        .rotationEffect(.degrees(showsMoreDetails ? 180 : 0))
                }
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isButton)

            if showsMoreDetails {
                VStack(alignment: .leading, spacing: 14) {
                    Divider().overlay(Color.bloomLine)

                    HStack {
                        Text("Статус").font(.app(size: 15))
                        Spacer()
                        Picker("Статус", selection: $state) {
                            ForEach(ProductState.selectableCases) { status in
                                Text(status.title).tag(status)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Color.bloomInk)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        smallLabel("Где лежит")
                        plainField("Например, ванная · верхняя полка", text: $storageLocation)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        smallLabel("Комментарий")
                        TextField("", text: $comment,
                                  prompt: Text("Можно добавить в любой момент").foregroundStyle(Color.bloomMuted),
                                  axis: .vertical)
                            .lineLimit(3...6)
                            .font(.app(size: 15))
                            .padding(14)
                            .background(Color.bloomCanvas, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    Stepper(value: $paoMonths, in: 0...60) {
                        Text("После вскрытия: \(paoMonths > 0 ? "\(paoMonths) мес" : "не указано")")
                            .font(.app(size: 15))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        OptionalDatePicker(title: "Дата покупки / получения", date: $purchaseDate)
                    }
                    .font(.app(size: 15))

                    Group {
                        Toggle("Путешествия", isOn: $isTravel)
                        Toggle("Любимое", isOn: $isFavorite)
                        Toggle("Подарок от бренда", isOn: $isBrandGift)
                        if isBrandGift {
                            HStack {
                                Text("Получение")
                                Spacer()
                                Picker("Получение", selection: $selectedShipmentID) {
                                    Text("Не выбрано").tag(PersistentIdentifier?.none)
                                    ForEach(shipments) { shipment in
                                        Text(shipment.brandName.isEmpty ? "Без названия" : shipment.brandName)
                                            .tag(PersistentIdentifier?.some(shipment.persistentModelID))
                                    }
                                }
                                .pickerStyle(.menu)
                                .tint(Color.bloomInk)
                            }
                        }
                        Toggle("Сделать обзор", isOn: $needsReview)
                        Toggle("Не понравилось", isOn: $isDisliked)
                    }
                    .font(.app(size: 15))
                    .tint(Color.bloomInk)
                }
                .foregroundStyle(Color.bloomInk)
                .padding(.bottom, 16)
            }
        }
        .padding(.horizontal, 16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    // MARK: - Общие куски

    private func topBar<Trailing: View>(leading: String, leadingLabel: String, leadingAction: @escaping () -> Void,
                                        @ViewBuilder trailing: () -> Trailing) -> some View {
        VStack(spacing: 14) {
            HStack {
                RoundIconButton(systemName: leading, label: leadingLabel, action: leadingAction)
                Spacer()
                trailing()
            }
            // Прогресс из двух сегментов вместо подписи «Шаг N из 2».
            HStack(spacing: 6) {
                ForEach(1...2, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? Color.bloomInk : Color.bloomLine)
                        .frame(height: 3)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Шаг \(step) из 2")
        }
        .padding(.top, 8)
    }

    private func bottomAction(title: String, showsArrow: Bool, isEnabled: Bool,
                              action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            Button(action: action) {
                HStack(spacing: 10) {
                    Text(title)
                    if showsArrow { Image(systemName: "arrow.right").font(.system(size: 15, weight: .bold)) }
                }
            }
            .buttonStyle(BloomPrimaryButtonStyle())
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.4)
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.bloomCanvas.ignoresSafeArea(edges: .bottom))
    }

    /// Квадрат фото: фото пользователя или шейдер «Два пятна» с камерой.
    @ViewBuilder
    private func photoSquare(size: CGFloat, radius: CGFloat) -> some View {
        if let photoData, let image = UIImage(data: photoData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            ZStack {
                Color.white
                Image(systemName: "camera")
                    .font(.system(size: size * 0.32, weight: .regular))
                    .foregroundStyle(Color.bloomMuted)
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
        }
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(.app(size: 13, weight: .medium))
            .foregroundStyle(Color.bloomMuted)
    }

    private func smallLabel(_ title: String) -> some View {
        Text(title)
            .font(.app(size: 13, weight: .medium))
            .foregroundStyle(Color.bloomMuted)
    }

    private func bloomTextField(_ prompt: String, text: Binding<String>, field: Field) -> some View {
        TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color(hex: 0xA7A3B3)))
            .font(.app(size: 17))
            .foregroundStyle(Color.bloomInk)
            .focused($focus, equals: field)
            .autocorrectionDisabled(field == .brand)
            .textInputAutocapitalization(field == .brand ? .never : .sentences)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(focus == field ? Color.bloomInk : .clear, lineWidth: 1.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func plainField(_ prompt: String, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color.bloomMuted))
            .font(.app(size: 15))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Color.bloomCanvas, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func goTo(step newStep: Int) {
        focus = nil
        if newStep == 2, step == 1 { isTravel = kind == .travel }
        if newStep == 1, isTravel { kind = .travel }
        withAnimation(.snappy) { step = newStep }
    }

    /// Если пришла своя категория — раскрыть её раздел на первом шаге.
    private func syncSectionFromCustomCategory() {
        guard !customCategoryID.isEmpty,
              let custom = customCategories.first(where: { $0.id == customCategoryID }),
              let section = TaxonomyCatalog.sections.first(where: { $0.id == custom.sectionKey }) else { return }
        area = section.area
        kind = section.group == .makeup ? .makeup : .care
    }

    private func save() {
        let cleanedName = trimmedName
        guard !cleanedName.isEmpty else { return }
        let cleanedBrand = trimmedBrand
        let product = Product(name: cleanedName, brand: cleanedBrand)
        product.category = category ?? .other
        product.customCategoryID = customCategoryID
        product.hasCategory = category != nil || !customCategoryID.isEmpty
        product.changeState(to: state)
        product.storageLocation = storageLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        product.reviewText = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        product.purchaseDate = purchaseDate
        product.openingDate = openingDate
        product.expiryDate = expiryDate
        product.paoMonths = paoMonths
        product.isFavorite = isFavorite
        product.isBrandGift = isBrandGift
        product.needsReview = needsReview
        product.isDisliked = isDisliked
        product.isTravel = isTravel
        product.source = isBrandGift ? .brandPR : .bought
        product.photoData = photoData
        if let selectedShipmentID {
            product.shipment = shipments.first { $0.persistentModelID == selectedShipmentID }
        }
        if !cleanedBrand.isEmpty {
            var brandsByKey = Dictionary(uniqueKeysWithValues: brands.map { ($0.key, $0) })
            AppBootstrap.ensureBrand(cleanedBrand, isCustom: true, context: modelContext, brands: &brandsByKey)
        }
        modelContext.insert(product)
        try? modelContext.save()
        dismiss()
        let total = (try? modelContext.fetchCount(FetchDescriptor<Product>())) ?? 0
        CelebrationCenter.shared.shelfGrew(to: total)
    }
}
