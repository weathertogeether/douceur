import SwiftUI
import SwiftData
import PhotosUI

struct AddProductView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var brands: [Brand]
    @Query private var shipments: [BrandShipment]

    @State private var name = ""
    @State private var brand: String
    @State private var category: ProductCategory?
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
    @State private var selectedShipmentID: PersistentIdentifier?
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?

    init(prefilledBrand: String = "", prefilledCategory: ProductCategory? = nil) {
        _brand = State(initialValue: prefilledBrand)
        _category = State(initialValue: prefilledCategory)
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Для создания достаточно названия")
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.appSecondary)

                    photoPicker
                    field(title: "Название · обязательно", text: $name, prompt: "Название")

                    VStack(alignment: .leading, spacing: 8) {
                        fieldLabel("Бренд · необязательно")
                        NavigationLink(destination: BrandPickerView(selectedBrand: $brand)) {
                            selectionLabel(brand.isEmpty ? "Без бренда" : brand)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Бренд")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        fieldLabel("Раздел и категория")
                        NavigationLink(destination: CategoryPickerView(selection: $category)) {
                            selectionLabel(category?.title ?? "Выбрать позже")
                        }
                        .buttonStyle(.plain)
                    }

                    field(title: "Где лежит", text: $storageLocation, prompt: "Например, ванная · верхняя полка")

                    VStack(alignment: .leading, spacing: 8) {
                        fieldLabel("Комментарий")
                        TextField("Можно добавить в любой момент", text: $comment, axis: .vertical)
                            .lineLimit(3...6)
                            .font(.app(size: 14))
                            .padding(16)
                            .background(Color.appPaper, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    VStack(spacing: 12) {
                        Picker("Статус", selection: $state) {
                            ForEach(ProductState.selectableCases) { status in
                                Text(status.title).tag(status)
                            }
                        }
                        .pickerStyle(.menu)
                        OptionalDatePicker(title: "Дата вскрытия", date: $openingDate)
                        OptionalDatePicker(title: "Срок годности", date: $expiryDate)
                        Stepper(
                            "После вскрытия: \(paoMonths > 0 ? "\(paoMonths) мес." : "не указано")",
                            value: $paoMonths,
                            in: 0...60
                        )
                        OptionalDatePicker(title: "Дата покупки / получения", date: $purchaseDate)
                    }
                    .font(.app(size: 14))
                    .padding(16)
                    .appCard(radius: 22)

                    VStack(spacing: 10) {
                        Toggle("Любимое", isOn: $isFavorite)
                        Toggle("Подарок от бренда", isOn: $isBrandGift)
                        Toggle("Сделать обзор", isOn: $needsReview)
                        Toggle("Не понравилось", isOn: $isDisliked)
                        if isBrandGift {
                            Picker("Получение", selection: $selectedShipmentID) {
                                Text("Не выбрано").tag(PersistentIdentifier?.none)
                                ForEach(shipments) { shipment in
                                    Text(shipment.brandName.isEmpty ? "Без названия" : shipment.brandName)
                                        .tag(PersistentIdentifier?.some(shipment.persistentModelID))
                                }
                            }
                        }
                    }
                    .font(.app(size: 14))
                    .padding(16)
                    .appCard(radius: 22)

                    Text("Новое отмечается зелёной звездой на 7 дней. Статус, значки и сроки можно изменить позже.")
                        .font(.app(size: 12))
                        .foregroundStyle(Color.appSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button(action: save) {
                        Text("Создать карточку")
                    }
                    .buttonStyle(AppPrimaryButtonStyle())
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("Новое средство")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") { save() }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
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

    private var photoPicker: some View {
        PhotosPicker(selection: $photoItem, matching: .images) {
            HStack(spacing: 12) {
                if let photoData, let image = UIImage(data: photoData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    Image(systemName: "camera")
                        .font(.system(size: 20, weight: .medium))
                        .frame(width: 56, height: 56)
                        .background(Color.appLavender, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                Text(photoData == nil ? "Добавить фото · необязательно" : "Изменить фото")
                    .font(.app(size: 14, weight: .medium))
                Spacer()
            }
            .foregroundStyle(Color.appInk)
        }
        .buttonStyle(.plain)
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.app(size: 10, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(Color.appSecondary)
    }

    private func field(title: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel(title)
            TextField(prompt, text: text)
                .font(.app(size: 14))
                .padding(16)
                .background(Color.appPaper, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func selectionLabel(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.app(size: 14, weight: .medium))
                .foregroundStyle(title == "Выбрать позже" || title == "Без бренда" ? Color.appSecondary : Color.appInk)
                .lineLimit(1)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.appSecondary)
        }
        .padding(16)
        .background(Color.appPaper, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func save() {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty else { return }
        let cleanedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let product = Product(name: cleanedName, brand: cleanedBrand)
        product.category = category ?? .other
        product.hasCategory = category != nil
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
    }
}
