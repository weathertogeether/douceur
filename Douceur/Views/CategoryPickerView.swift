import SwiftUI
import SwiftData

struct CategoryPickerView: View {
    @Binding var selection: ProductCategory?
    @Binding var customCategoryID: String
    /// Типы, где без Pro мест больше нет: неактивны (`Lifecycle.fullKeys`).
    var fullKeys: Set<String> = []
    /// Зона, в которую попадёт «Другое»: у каждой зоны свои 5 мест (R21-2).
    var otherSection = ""
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]
    @Query(sort: \CustomSection.createdAt) private var customSections: [CustomSection]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Button {
                selection = nil
                customCategoryID = ""
                dismiss()
            } label: {
                HStack {
                    Text(L("Выбрать позже"))
                    Spacer()
                    if selection == nil && customCategoryID.isEmpty {
                        Image(systemName: "checkmark").accessibilityLabel(L("Выбрано"))
                            .foregroundStyle(Color.bloomInk)
                    }
                }
            }
            .foregroundStyle(Color.bloomInk)

            if !fullKeys.isEmpty {
                Text(L("«\(Lifecycle.freeLimit) из \(Lifecycle.freeLimit)»: в типе уже максимум средств без Pro."))
                    .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
            }

            ForEach(TaxonomyCatalog.sections) { section in
                Section(section.title) {
                    ForEach(section.categories) { category in
                        categoryRow(category)
                    }
                    ForEach(customCategories.filter { $0.sectionKey == section.id }) { customRow($0) }
                }
            }

            ForEach(customSections) { section in
                let items = customCategories.filter { $0.sectionKey == section.id }
                if !items.isEmpty {
                    Section(section.title) {
                        ForEach(items) { customRow($0) }
                    }
                }
            }

            Section(L("Другое")) {
                ForEach(ProductCategory.allCases.filter { $0.group == .other }) { category in
                    categoryRow(category)
                }
            }
        }
        .navigationTitle(L("Раздел и категория"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func categoryRow(_ category: ProductCategory) -> some View {
        let full = fullKeys.contains(Lifecycle.limitKey(category: category, customCategoryID: "", section: otherSection))
        return Button {
            selection = category
            customCategoryID = ""
            dismiss()
        } label: {
            HStack {
                Text(category.title)
                Spacer()
                if full { Text(L("\(Lifecycle.freeLimit) из \(Lifecycle.freeLimit)")) }
                if selection == category && customCategoryID.isEmpty {
                    Image(systemName: "checkmark").accessibilityLabel(L("Выбрано"))
                        .foregroundStyle(Color.bloomInk)
                }
            }
        }
        .foregroundStyle(full ? Color.bloomChevron : Color.bloomInk)
        .disabled(full)
    }

    private func customRow(_ custom: CustomCategory) -> some View {
        let full = fullKeys.contains(Lifecycle.limitKey(category: nil, customCategoryID: custom.id))
        return Button {
            selection = nil
            customCategoryID = custom.id
            dismiss()
        } label: {
            HStack {
                Text(custom.title)
                Spacer()
                if full { Text(L("\(Lifecycle.freeLimit) из \(Lifecycle.freeLimit)")) }
                if customCategoryID == custom.id {
                    Image(systemName: "checkmark").accessibilityLabel(L("Выбрано"))
                        .foregroundStyle(Color.bloomInk)
                }
            }
        }
        .foregroundStyle(full ? Color.bloomChevron : Color.bloomInk)
        .disabled(full)
    }
}
