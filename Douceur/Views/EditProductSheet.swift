import SwiftUI
import SwiftData

/// «Изменить»: название, бренд, тип и количество уже сохранённого средства (BUG-08).
/// Оценки, заметка, фото и даты остаются как были.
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
    @State private var showsLimit = false
    @FocusState private var focus: Field?
    private enum Field { case name, brand }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    BloomSheetHeader(title: "Изменить", doneTitle: "Сохранить") { save() }
                    label("Название")
                    field("Название", text: $name, field: .name)
                    label("Бренд").padding(.top, 4)
                    field("Бренд", text: $brand, field: .brand)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    label("Тип").padding(.top, 4)
                    NavigationLink {
                        CategoryPickerView(selection: $category, customCategoryID: $customCategoryID, fullKeys: fullKeys)
                    } label: {
                        HStack {
                            Text(typeTitle).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                            Spacer()
                            Text("Изменить").font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                            Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.bloomChevron)
                        }
                        .padding(.horizontal, 18)
                        .frame(minHeight: 56)
                        .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    HStack {
                        Text("Количество").font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                        Spacer()
                        Stepper("\(quantity) шт.", value: $quantity, in: 1...20)
                            .font(.app(size: 15))
                            .fixedSize()
                    }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 56)
                    .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.top, 4)
                    Text("Оценки, заметка, фото и даты останутся как были.")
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
        .onAppear {
            name = product.name
            brand = product.brand
            category = product.hasCategory && product.customCategoryID.isEmpty ? product.category : nil
            customCategoryID = product.customCategoryID
            quantity = max(product.quantity, 1)
        }
    }

    /// Заполненные без Pro типы; свой нынешний тип средства доступен всегда.
    private var fullKeys: Set<String> {
        guard product.isOnShelf else { return [] }
        let all = (try? modelContext.fetch(FetchDescriptor<Product>())) ?? []
        return Lifecycle.fullKeys(all).subtracting([product.limitKey])
    }

    private var typeTitle: String {
        if let custom = customCategories.first(where: { $0.id == customCategoryID }) { return custom.title }
        return category?.title ?? "Без типа"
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

    private func save() {
        // Смена типа — это «добавить в другой тип»: лимит бесплатной версии действует и здесь (NEW-02).
        let newKey = Lifecycle.limitKey(category: category, customCategoryID: customCategoryID)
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
        product.customCategoryID = customCategoryID
        product.category = category ?? (customCategoryID.isEmpty ? .other : product.category)
        if product.category != .other || !customCategoryID.isEmpty { product.otherSectionKey = "" }
        product.hasCategory = category != nil || !customCategoryID.isEmpty
        product.quantity = quantity
        try? modelContext.save()
        dismiss()
    }
}
