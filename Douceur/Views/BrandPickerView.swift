import SwiftUI
import SwiftData

struct BrandPickerView: View {
    @Binding var selectedBrand: String
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Brand.name) private var brands: [Brand]
    @State private var searchText = ""
    @State private var showsAddBrand = false
    @State private var newBrandName = ""

    private var filteredBrands: [Brand] {
        let query = Brand.key(for: searchText)
        guard !query.isEmpty else { return brands }
        return brands.filter { Brand.key(for: $0.name).contains(query) }
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Color.appSecondary)
                    TextField("Найти бренд", text: $searchText)
                        .textInputAutocapitalization(.never)
                }
            }
            Button {
                selectedBrand = ""
                dismiss()
            } label: {
                HStack {
                    Text("Без бренда")
                    Spacer()
                    if selectedBrand.isEmpty {
                        Image(systemName: "checkmark")
                            .foregroundStyle(Color.appViolet)
                    }
                }
            }
            .foregroundStyle(Color.appInk)

            Section(searchText.isEmpty ? "Бренды" : "Подсказки по мере ввода") {
                ForEach(Array(filteredBrands.prefix(100))) { brand in
                    Button {
                        selectedBrand = brand.name
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(brand.name)
                                Text(brand.isCustom ? "Ваш бренд" : "Бренд из справочника")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if Brand.key(for: selectedBrand) == brand.key {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.appViolet)
                            }
                        }
                    }
                    .foregroundStyle(Color.appInk)
                }
                if filteredBrands.count > 100 {
                    Text("Уточните запрос, чтобы сократить список")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button {
                    newBrandName = searchText
                    showsAddBrand = true
                } label: {
                    Label("Добавить свой бренд · бесплатно", systemImage: "plus")
                }
            }
        }
        .navigationTitle("Выбор бренда")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово") { dismiss() }
            }
        }
        .sheet(isPresented: $showsAddBrand) {
            AddBrandView(initialName: newBrandName) { brand in
                selectedBrand = brand.name
                dismiss()
            }
        }
    }

}
