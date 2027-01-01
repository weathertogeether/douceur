import SwiftUI
import SwiftData

// MARK: - Дизайн r14: иконки своих подкатегорий (вместо папки)

struct CategoryIcon: Identifiable, Hashable {
    let symbol: String
    let name: String
    let paletteKey: Int
    var id: String { symbol }

    var palette: MarkPalette { CategoryIcons.palettes[paletteKey % CategoryIcons.palettes.count] }

    static func == (a: CategoryIcon, b: CategoryIcon) -> Bool { a.symbol == b.symbol }
    func hash(into h: inout Hasher) { h.combine(symbol) }
}

enum CategoryIcons {
    static let palettes: [MarkPalette] = [.lavender, .aqua, .gold, .mint, .aqua, .lavender, .gold, .mint]

    /// 16 простых значков: уход, макияж, сезоны, поводы. Цвет у каждого свой и постоянный.
    static let all: [CategoryIcon] = [
        CategoryIcon(symbol: "sparkles", name: L("Сияние"), paletteKey: 0),
        CategoryIcon(symbol: "drop", name: L("Капля"), paletteKey: 4),
        CategoryIcon(symbol: "leaf", name: L("Лист"), paletteKey: 3),
        CategoryIcon(symbol: "sun.max", name: L("Солнце"), paletteKey: 6),
        CategoryIcon(symbol: "moon.stars", name: L("Ночь"), paletteKey: 5),
        CategoryIcon(symbol: "heart", name: L("Сердце"), paletteKey: 1),
        CategoryIcon(symbol: "star", name: L("Звезда"), paletteKey: 6),
        CategoryIcon(symbol: "gift", name: L("Подарок"), paletteKey: 5),
        CategoryIcon(symbol: "paintbrush.pointed", name: L("Кисть"), paletteKey: 1),
        CategoryIcon(symbol: "eye", name: L("Глаза"), paletteKey: 0),
        CategoryIcon(symbol: "bubbles.and.sparkles", name: L("Очищение"), paletteKey: 4),
        CategoryIcon(symbol: "snowflake", name: L("Холод"), paletteKey: 7),
        CategoryIcon(symbol: "flame", name: L("Тепло"), paletteKey: 2),
        CategoryIcon(symbol: "testtube.2", name: L("Пробники"), paletteKey: 3),
        CategoryIcon(symbol: "suitcase.rolling", name: L("Поездки"), paletteKey: 7),
        CategoryIcon(symbol: "crown", name: L("Люкс"), paletteKey: 2),
    ]

    static let fallback = "sparkles"

    static func icon(for symbol: String) -> CategoryIcon {
        all.first { $0.symbol == symbol } ?? all[0]
    }
}

/// Значок своей подкатегории: цветной символ на пастельной плашке.
struct CategoryIconPlate: View {
    var symbol: String
    var size: CGFloat = 40
    var circle = true

    var body: some View {
        let icon = CategoryIcons.icon(for: symbol)
        Image(systemName: icon.symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(icon.palette.ink)
            .frame(width: size, height: size)
            .background(icon.palette.soft,
                        in: RoundedRectangle(cornerRadius: circle ? size / 2 : size * 0.32, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Чип своей подкатегории в ряду типов: маленький цветной значок + название.
struct CustomCategoryChip: View {
    var title: String
    var symbol: String
    var isOn: Bool
    var action: () -> Void

    var body: some View {
        Button {
            action()
            Haptics.selection()
        } label: {
            HStack(spacing: 6) {
                CategoryIconPlate(symbol: symbol, size: 24)
                Text(title)
                    .font(.app(size: 15, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? Color.bloomOnInk : Color.bloomInk)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 190, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 7)
            .padding(.trailing, 16)
            .frame(height: 38)
            .background(isOn ? Color.bloomInk : Color.bloomCard, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? Color.clear : Color.bloomCardLine, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Создание и редактирование своей подкатегории: название + выбор значка из 16.
struct SubcategoryEditorSheet: View {
    enum Mode {
        case create(sectionKey: String, insideZone: Bool = false)
        case edit(CustomCategory)
    }

    let mode: Mode
    var onSaved: (CustomCategory) -> Void = { _ in }
    @State private var hitLimit = false
    var onDelete: ((CustomCategory) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var title: String
    @State private var symbol: String
    @FocusState private var focused: Bool
    @State private var confirmsDelete = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    init(mode: Mode, prefillTitle: String = "", prefillSymbol: String? = nil,
         onSaved: @escaping (CustomCategory) -> Void = { _ in }, onDelete: ((CustomCategory) -> Void)? = nil) {
        self.mode = mode
        self.onSaved = onSaved
        self.onDelete = onDelete
        switch mode {
        case .create:
            _title = State(initialValue: String(prefillTitle.prefix(CustomTaxonomy.maxTitleLength)))
            _hitLimit = State(initialValue: prefillTitle.count > CustomTaxonomy.maxTitleLength)
            _symbol = State(initialValue: prefillSymbol ?? CategoryIcons.fallback)
        case .edit(let c):
            _title = State(initialValue: c.title)
            _symbol = State(initialValue: c.symbol.isEmpty ? CategoryIcons.fallback : c.symbol)
        }
    }

    @Query private var allCategories: [CustomCategory]

    private var isEdit: Bool { if case .edit = mode { true } else { false } }
    private var clean: String { CustomTaxonomy.clean(title) }
    private var sectionKey: String {
        switch mode {
        case .create(let key, _): key
        case .edit(let c): c.sectionKey
        }
    }
    private var editing: CustomCategory? { if case .edit(let c) = mode { c } else { nil } }
    private var isDuplicate: Bool {
        CustomTaxonomy.isDuplicate(clean, sectionKey: sectionKey, categories: allCategories, excluding: editing)
    }
    private var placeHint: String {
        let inside: Bool
        switch mode {
        case .create(_, let value): inside = value
        case .edit(let c): inside = c.insideZone
        }
        guard inside else { return isEdit ? L("Стоит на полке рядом с зонами раздела.") : L("Появится на полке рядом с зонами раздела.") }
        let zone = TaxonomyCatalog.section(id: sectionKey)?.shortTitle
        return zone.map { L("\(isEdit ? L("Стоит") : L("Появится")) внутри зоны «\($0)».") } ?? L("Появится рядом с типами этой зоны.")
    }
    private var canSave: Bool { !clean.isEmpty && !isDuplicate && clean.count <= CustomTaxonomy.maxTitleLength }

    var body: some View {
        ZStack {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BloomSheetHeader(title: isEdit ? L("Изменить") : L("Своя категория"),
                                     doneTitle: isEdit ? L("Сохранить") : L("Создать"), doneDisabled: !canSave) { save() }
                        .opacity(1)

                    // Как будет выглядеть: значок и название рядом с типами зоны.
                    HStack(spacing: 14) {
                        CategoryIconPlate(symbol: symbol, size: 56)
                            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: symbol)
                        TextField(L("Например, Кушоны"), text: $title)
                            .font(.app(size: 20, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .submitLabel(.done)
                            .focused($focused)
                            .onChange(of: title) { _, new in
                                // Длиннее предела не пишем, но и не молчим: внизу подсказка и счётчик (QA W5).
                                if new.count > CustomTaxonomy.maxTitleLength {
                                    title = String(new.prefix(CustomTaxonomy.maxTitleLength))
                                    hitLimit = true
                                } else if new.count < CustomTaxonomy.maxTitleLength {
                                    hitLimit = false
                                }
                            }
                            .onSubmit { if canSave { save() } }
                    }
                    .padding(14)
                    .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .bloomCardShadow()
                    .padding(.top, 18)

                    HStack(alignment: .firstTextBaseline) {
                        Text(isDuplicate ? L("Такая категория уже есть")
                             : hitLimit ? L("Не больше \(CustomTaxonomy.maxTitleLength) знаков")
                             : placeHint)
                            .font(.app(size: 13, weight: isDuplicate || hitLimit ? .semibold : .regular))
                            .foregroundStyle(isDuplicate || hitLimit ? Color.bloomExpText : Color.bloomMuted)
                        Spacer(minLength: 8)
                        if title.count >= CustomTaxonomy.maxTitleLength - 6 {
                            Text("\(title.count)/\(CustomTaxonomy.maxTitleLength)")
                                .font(.app(size: 13, weight: .medium).monospacedDigit())
                                .foregroundStyle(hitLimit ? Color.bloomExpText : Color.bloomMuted)
                                .accessibilityLabel(L("\(title.count) из \(CustomTaxonomy.maxTitleLength) знаков"))
                        }
                    }
                    .padding(.top, 8)
                    .padding(.horizontal, 4)

                    Text(L("Значок")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.top, 22)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(CategoryIcons.all) { icon in
                            let on = icon.symbol == symbol
                            Button {
                                Haptics.selection()
                                withAnimation(.snappy) { symbol = icon.symbol }
                            } label: {
                                CategoryIconPlate(symbol: icon.symbol, size: 60)
                                    .padding(4)
                                    .overlay {
                                        Circle().strokeBorder(on ? Color.bloomInk : .clear, lineWidth: 2)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(icon.name)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .bloomCardShadow()
                    .padding(.top, 10)

                    if case .edit(let c) = mode {
                        Button {
                            Haptics.warning()
                            confirmsDelete = true
                        } label: {
                            Text(L("Удалить категорию"))
                                .font(.app(size: 15, weight: .semibold))
                                .foregroundStyle(Color.bloomExpText)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .bloomSurface(Capsule())
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 18)
                        Text(L("Средства не удалятся: останутся в этом разделе, в «Другом»."))
                            .font(.app(size: 13))
                            .foregroundStyle(Color.bloomMuted)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 30)
            }
        }
        .presentationDragIndicator(.visible)
        // Новая категория начинается с названия: клавиатура открывается сразу, как лист встал на место (R15-14).
        .task {
            guard !isEdit else { return }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            focused = true
        }
        .confirmationDialog(L("Удалить свою категорию?"), isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button(L("Удалить категорию"), role: .destructive) {
                if case .edit(let c) = mode { onDelete?(c) }
                dismiss()
            }
        } message: {
            Text(L("Средства не удалятся: останутся в этом разделе, в «Другом»."))
        }
    }

    private func save() {
        guard canSave else { focused = true; return }
        switch mode {
        case .create(let key, let insideZone):
            let custom = CustomCategory(title: clean, sectionKey: key, insideZone: insideZone)
            custom.symbol = symbol
            modelContext.insert(custom)
            try? modelContext.save()
            onSaved(custom)
        case .edit(let c):
            c.title = clean
            c.symbol = symbol
            try? modelContext.save()
            onSaved(c)
        }
        dismiss()
    }
}
