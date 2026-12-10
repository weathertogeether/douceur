import SwiftUI
import SwiftData
import PhotosUI

/// Быстрое добавление баночки: фото, название, пара дат — готово.
struct AddProductView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var shipments: [BrandShipment]

    @State private var name = ""
    @State private var brand = ""
    @State private var beautyGroup: BeautyGroup = .care
    @State private var beautyArea: BeautyArea = .face
    @State private var category: ProductCategory = .cream
    @State private var source: ProductSource = .bought
    @State private var state: ProductState = .purchased
    @State private var quantity = 1
    @State private var purchaseDate: Date?
    @State private var openingDate: Date?
    @State private var expiryDate: Date?
    @State private var paoMonths = 0
    @State private var tagsText = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var selectedShipmentID: PersistentIdentifier?

    private var availableCategories: [ProductCategory] {
        ProductCategory.allCases.filter {
            $0.group == beautyGroup && (beautyGroup == .other ? $0.area == nil : $0.area == beautyArea)
        }
    }

    var body: some View {
        Form {
            Section {
                HStack {
                    Spacer()
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        if let photoData, let uiImage = UIImage(data: photoData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            VStack(spacing: 6) {
                                Image(systemName: "camera")
                                    .font(.title)
                                Text("Фото")
                                    .font(.caption)
                            }
                            .foregroundStyle(.secondary)
                            .frame(width: 96, height: 96)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }

            Section("Продукт") {
                TextField("Название", text: $name)
                TextField("Бренд", text: $brand)
                Stepper("Количество: \(quantity)", value: $quantity, in: 1...99)
            }

            Section("Категория") {
                Picker("Раздел", selection: $beautyGroup) {
                    ForEach(BeautyGroup.allCases) { Text($0.title).tag($0) }
                }
                if beautyGroup != .other {
                    Picker("Зона", selection: $beautyArea) {
                        ForEach(BeautyArea.allCases) { Text($0.title).tag($0) }
                    }
                }
                Picker("Подкатегория", selection: $category) {
                    ForEach(availableCategories) { Text($0.title).tag($0) }
                }
            }

            Section("Происхождение") {
                Picker("Откуда", selection: $source) {
                    ForEach(ProductSource.allCases) { Text($0.title).tag($0) }
                }
                if source == .brandPR {
                    Picker("Получение", selection: $selectedShipmentID) {
                        Text("Не выбрано").tag(PersistentIdentifier?.none)
                        ForEach(shipments) { shipment in
                            Text(shipment.brandName.isEmpty ? "Без названия" : shipment.brandName)
                                .tag(PersistentIdentifier?.some(shipment.persistentModelID))
                        }
                    }
                }
                OptionalDatePicker(title: "Дата покупки / получения", date: $purchaseDate)
            }

            Section("Сроки") {
                OptionalDatePicker(title: "Дата вскрытия", date: $openingDate)
                OptionalDatePicker(title: "Срок годности", date: $expiryDate)
                Stepper(
                    "После вскрытия: \(paoMonths > 0 ? "\(paoMonths) мес." : "не указано")",
                    value: $paoMonths,
                    in: 0...36
                )
            }

            Section("Состояние") {
                Picker("Состояние", selection: $state) {
                    ForEach(ProductState.allCases) { Text($0.title).tag($0) }
                }
                TextField("Теги через запятую", text: $tagsText)
            }
        }
        .navigationTitle("Новая баночка")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") { save() }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onChange(of: photoItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self) {
                    photoData = data
                }
            }
        }
        .onChange(of: source) { _, newSource in
            if newSource != .brandPR { selectedShipmentID = nil }
        }
        .onChange(of: beautyGroup) { _, _ in
            category = availableCategories.first ?? .other
        }
        .onChange(of: beautyArea) { _, _ in
            category = availableCategories.first ?? .other
        }
    }

    private func save() {
        let product = Product(
            name: name.trimmingCharacters(in: .whitespaces),
            brand: brand.trimmingCharacters(in: .whitespaces)
        )
        product.category = category
        product.source = source
        product.state = state
        product.quantity = quantity
        product.purchaseDate = purchaseDate
        product.openingDate = openingDate
        product.expiryDate = expiryDate
        product.paoMonths = paoMonths
        product.tags = tagsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        product.photoData = photoData
        if let selectedShipmentID {
            product.shipment = shipments.first { $0.persistentModelID == selectedShipmentID }
        }
        modelContext.insert(product)
        dismiss()
    }
}
