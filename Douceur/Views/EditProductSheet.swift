import SwiftUI
import SwiftData

/// «Изменить»: название, бренд, тип и количество уже сохранённого средства (BUG-08).
/// Фото тоже меняется здесь. Оценки, заметка и даты остаются как были.
struct EditProductSheet: View {
    @Bindable var product: Product
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var brands: [Brand]
    @Query private var customCategories: [CustomCategory]

    @State private var name = ""
    @State private var brand = ""
    @State private var category: ProductCategory?
    @State private var customCategoryID = ""
    @State private var quantity = 1
    @State private var photo: Data?
    @State private var showsPhotoMenu = false
    @State private var showsLimit = false
    @FocusState private var focus: Field?
    private enum Field { case name, brand }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    BloomSheetHeader(title: L("Изменить"), doneTitle: L("Сохранить"), onCancel: { dismiss() }) { save() }
                    photoRow
                    label(L("Название"))
                    field(L("Название"), text: $name, field: .name)
                    label(L("Бренд")).padding(.top, 4)
                    field(L("Бренд"), text: $brand, field: .brand)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    label(L("Тип")).padding(.top, 4)
                    NavigationLink {
                        CategoryPickerView(selection: $category, customCategoryID: $customCategoryID, fullKeys: fullKeys,
                                           otherSection: otherSection)
                    } label: {
                        HStack {
                            Text(typeTitle).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                            Spacer()
                            Text(L("Изменить")).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                            Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.bloomChevron)
                        }
                        .padding(.horizontal, 18)
                        .frame(minHeight: 56)
                        .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    HStack {
                        Text(L("Количество")).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                        Spacer()
                        Stepper(L("\(quantity) шт."), value: $quantity, in: 1...20)
                            .font(.app(size: 15))
                            .fixedSize()
                    }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 56)
                    .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.top, 4)
                    Text(L("Оценки, заметка и даты останутся как были."))
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(BloomBackground())
            .toolbar(.hidden, for: .navigationBar)
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneBar()
        }
        .presentationCornerRadius(32)
        .sheet(isPresented: $showsLimit) { ProLimitSheet(typeTitle: typeTitle) }
        .modifier(ProductPhotoMenu(isPresented: $showsPhotoMenu, photo: photo,
                                   query: WebPhoto.query(brand: brand, name: name),
                                   onPhoto: { photo = $0 }, onDelete: { photo = nil }))
        .onAppear {
            name = product.name
            brand = product.brand
            category = product.hasCategory && product.customCategoryID.isEmpty ? product.category : nil
            customCategoryID = product.customCategoryID
            quantity = max(product.quantity, 1)
            photo = product.photoData
        }
    }

    private var photoRow: some View {
        Button { focus = nil; showsPhotoMenu = true } label: {
            HStack(spacing: 14) {
                ZStack {
                    Color.bloomPlate
                    if let photo, let image = UIImage(data: photo) {
                        WholeProductPhoto(data: photo, image: image)
                    } else {
                        Image(systemName: "camera").font(.system(size: 18, weight: .medium)).foregroundStyle(Color.bloomMuted)
                    }
                }
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text(photo == nil ? L("Добавить фото") : L("Сменить или удалить фото"))
                    .font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
            .padding(12)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(photo == nil ? L("Добавить фото") : L("Сменить или удалить фото"))
        .accessibilityIdentifier("edit-photo")
    }

    /// Заполненные без Pro типы; свой нынешний тип средства доступен всегда.
    private var fullKeys: Set<String> {
        guard product.isOnShelf else { return [] }
        let all = (try? modelContext.fetch(FetchDescriptor<Product>())) ?? []
        return Lifecycle.fullKeys(all).subtracting([product.limitKey])
    }

    private var typeTitle: String {
        if let custom = customCategories.first(where: { $0.id == customCategoryID }) { return custom.title }
        return category?.title ?? L("Без типа")
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
    }

    private func field(_ prompt: String, text: Binding<String>, field: Field) -> some View {
        TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color(hex: 0xA7A3B3)))
            .font(.app(size: 17))
            .foregroundStyle(Color.bloomInk)
            .focused($focus, equals: field)
            .submitLabel(.done)
            .onSubmit { focus = nil }
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(focus == field ? Color.bloomInk : .clear, lineWidth: 1.5)
            }
    }

    /// Выбрали «Другое»: средство остаётся в зоне, где лежало (R21-2).
    private var otherSection: String { product.homeSectionKey(custom: customCategories) }

    private func save() {
        // Смена типа — это «добавить в другой тип»: лимит бесплатной версии действует и здесь (NEW-02).
        let newKey = Lifecycle.limitKey(category: category, customCategoryID: customCategoryID, section: otherSection)
        if product.isOnShelf, newKey != product.limitKey,
           !Lifecycle.canAdd(key: newKey, context: modelContext, excluding: product) {
            showsLimit = true
            return
        }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanName.isEmpty { product.name = cleanName }
        let cleanBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        product.brand = cleanBrand
        product.brandKey = Brand.key(for: cleanBrand)
        if !cleanBrand.isEmpty {
            var byKey = Dictionary(uniqueKeysWithValues: brands.map { ($0.key, $0) })
            AppBootstrap.ensureBrand(cleanBrand, isCustom: true, context: modelContext, brands: &byKey)
        }
        let section = category == .other && customCategoryID.isEmpty ? otherSection : ""
        product.customCategoryID = customCategoryID
        product.category = category ?? (customCategoryID.isEmpty ? .other : product.category)
        product.otherSectionKey = section
        product.hasCategory = category != nil || !customCategoryID.isEmpty
        product.quantity = quantity
        if product.photoData != photo { product.photoData = photo }
        try? modelContext.save()
        dismiss()
    }
}
