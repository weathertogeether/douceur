import SwiftUI
import SwiftData

struct AddBrandView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var brands: [Brand]
    @State private var name: String
    @State private var addedBrand: Brand?
    var onAdded: ((Brand) -> Void)?

    init(initialName: String = "", onAdded: ((Brand) -> Void)? = nil) {
        _name = State(initialValue: initialName)
        self.onAdded = onAdded
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Название бренда"), text: $name)
                        .textInputAutocapitalization(.words)
                } header: {
                    Text(L("Свой бренд"))
                } footer: {
                    Text(L("Бесплатно. Название появится в общем списке и подсказках при создании карточек."))
                }
            }
            .navigationTitle(L("Добавить бренд"))
            .keyboardDoneBar()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Отмена")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Добавить")) { addBrand() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onDisappear {
                if let addedBrand { onAdded?(addedBrand) }
            }
        }
    }

    private func addBrand() {
        var brandsByKey = Dictionary(uniqueKeysWithValues: brands.map { ($0.key, $0) })
        guard let brand = AppBootstrap.ensureBrand(
            name,
            isCustom: true,
            context: modelContext,
            brands: &brandsByKey
        ) else { return }
        try? modelContext.save()
        addedBrand = brand
        dismiss()
    }
}
