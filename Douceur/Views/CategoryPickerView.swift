import SwiftUI

struct CategoryPickerView: View {
    @Binding var selection: ProductCategory?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Button {
                selection = nil
                dismiss()
            } label: {
                HStack {
                    Text("Выбрать позже")
                    Spacer()
                    if selection == nil {
                        Image(systemName: "checkmark")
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
            dismiss()
        } label: {
            HStack {
                Text(category.title)
                Spacer()
                if selection == category {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.appViolet)
                }
            }
        }
        .foregroundStyle(Color.appInk)
    }
}
