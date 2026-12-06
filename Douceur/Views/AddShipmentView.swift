import SwiftUI
import SwiftData

struct AddShipmentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var brandName = ""
    @State private var contact = ""
    @State private var receivedDate = Date.now
    @State private var hasObligation = false
    @State private var obligationDetails = ""
    @State private var deadline: Date?
    @State private var notes = ""

    var body: some View {
        Form {
            Section("Бренд") {
                TextField("Название бренда", text: $brandName)
                TextField("Контакт", text: $contact)
                DatePicker("Дата получения", selection: $receivedDate, displayedComponents: .date)
            }

            Section("Договорённости") {
                Toggle("Есть обязательства", isOn: $hasObligation)
                if hasObligation {
                    TextField("Что нужно сделать: обзор, сторис, интеграция…", text: $obligationDetails, axis: .vertical)
                    OptionalDatePicker(title: "Дедлайн", date: $deadline)
                }
            }

            Section("Заметки") {
                TextField("Комментарий", text: $notes, axis: .vertical)
            }
        }
        .navigationTitle("Новое получение")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") { save() }
                    .disabled(brandName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let shipment = BrandShipment(brandName: brandName.trimmingCharacters(in: .whitespaces))
        shipment.contact = contact
        shipment.receivedDate = receivedDate
        shipment.hasObligation = hasObligation
        shipment.obligationDetails = obligationDetails
        shipment.deadline = deadline
        shipment.notes = notes
        modelContext.insert(shipment)
        dismiss()
    }
}
