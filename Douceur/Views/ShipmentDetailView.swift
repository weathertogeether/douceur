import SwiftUI
import SwiftData

/// Карточка получения от бренда: договорённости, дедлайн, продукты внутри.
struct ShipmentDetailView: View {
    @Bindable var shipment: BrandShipment

    var body: some View {
        Form {
            Section("Бренд") {
                TextField("Название бренда", text: $shipment.brandName)
                TextField("Контакт", text: $shipment.contact)
                DatePicker("Дата получения", selection: $shipment.receivedDate, displayedComponents: .date)
            }

            Section("Договорённости") {
                Toggle("Есть обязательства", isOn: $shipment.hasObligation)
                if shipment.hasObligation {
                    TextField("Что нужно сделать: обзор, сторис, интеграция…", text: $shipment.obligationDetails, axis: .vertical)
                    OptionalDatePicker(title: "Дедлайн", date: $shipment.deadline)
                    Picker("Статус", selection: $shipment.status) {
                        ForEach(ShipmentStatus.allCases) { status in
                            Text(status.title).tag(status)
                        }
                    }
                    TextField("Ссылка на публикацию", text: $shipment.publicationURL)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
            }

            Section("Продукты (\(shipment.products.count))") {
                if shipment.products.isEmpty {
                    Text("Чтобы привязать продукт, выбери источник «От бренда» в его карточке")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(shipment.products) { product in
                        NavigationLink(destination: ProductDetailView(product: product)) {
                            ProductRow(product: product)
                        }
                    }
                }
            }

            Section("Заметки") {
                TextField("Комментарий по договорённостям", text: $shipment.notes, axis: .vertical)
            }
        }
        .navigationTitle(shipment.brandName.isEmpty ? "Получение" : shipment.brandName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
