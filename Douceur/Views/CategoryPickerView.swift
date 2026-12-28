import SwiftUI
import SwiftData

struct CategoryPickerView: View {
    @Binding var selection: ProductCategory?
    @Binding var customCategoryID: String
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
                    Text("Выбрать позже")
                    Spacer()
                    if selection == nil && customCategoryID.isEmpty {
                        Image(systemName: "checkmark").accessibilityLabel("Выбрано")
                            .foregroundStyle(Color.appViolet)
                    }
                }
            }
            .foregroundStyle(Color.appInk)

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

            Section("Другое") {
                ForEach(ProductCategory.allCases.filter { $0.group == .other }) { category in
                    categoryRow(category)
                }
            }
        }
        .navigationTitle("Раздел и категория")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func categoryRow(_ category: ProductCategory) -> some View {
        Button {
            selection = category
            customCategoryID = ""
            dismiss()
        } label: {
            HStack {
                Text(category.title)
                Spacer()
                if selection == category && customCategoryID.isEmpty {
                    Image(systemName: "checkmark").accessibilityLabel("Выбрано")
                        .foregroundStyle(Color.appViolet)
                }
            }
        }
        .foregroundStyle(Color.appInk)
    }

    private func customRow(_ custom: CustomCategory) -> some View {
        Button {
            selection = nil
            customCategoryID = custom.id
            dismiss()
        } label: {
            HStack {
                Text(custom.title)
                Spacer()
                if customCategoryID == custom.id {
                    Image(systemName: "checkmark").accessibilityLabel("Выбрано")
                        .foregroundStyle(Color.appViolet)
                }
            }
        }
        .foregroundStyle(Color.appInk)
    }
}
