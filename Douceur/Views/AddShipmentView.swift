import SwiftUI
import SwiftData

/// «Новое получение» — в стиле приложения, как экран получения (белые блоки, даты «19 декабря 2026»).
struct AddShipmentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var brandName = ""
    @State private var contact = ""
    @State private var receivedDate: Date? = Calendar.current.startOfDay(for: .now)
    @State private var hasObligation = false
    @State private var obligationDetails = ""
    @State private var deadline: Date?
    @State private var notes = ""

    private var canSave: Bool { !brandName.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "xmark", label: "Отмена") { dismiss() }
                    Spacer()
                }
                .padding(.top, 4)

                BloomTitle(title: "Новое получение", subtitle: hasObligation ? "Сотрудничество" : "Подарок от бренда")
                    .padding(.top, 14)

                BloomFormSection(title: "Бренд") {
                    BloomFormField(prompt: "Название бренда", text: $brandName)
                    BloomFormDivider()
                    BloomFormField(prompt: "Контакт", text: $contact)
                    BloomFormDivider()
                    BloomDateRow(title: "Дата получения", date: $receivedDate, allowsClear: false)
                }

                BloomFormSection(title: "Договорённости") {
                    BloomToggleRow(title: "Есть обязательства", isOn: $hasObligation.animation(.snappy))
                    if hasObligation {
                        BloomFormDivider()
                        BloomFormField(prompt: "Что нужно сделать: обзор, сторис…", text: $obligationDetails, multiline: true)
                        BloomFormDivider()
                        BloomDateRow(title: "Дедлайн", date: $deadline, empty: "Без дедлайна")
                    }
                }

                BloomFormSection(title: "Заметки") {
                    BloomFormField(prompt: "Комментарий", text: $notes, multiline: true)
                }

                Button("Сохранить") { save() }
                    .buttonStyle(BloomPrimaryButtonStyle())
                    .disabled(!canSave)
                    .opacity(canSave ? 1 : 0.4)
                    .padding(.top, 28)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        .keyboardDoneBar()
    }

    private func save() {
        let shipment = BrandShipment(brandName: brandName.trimmingCharacters(in: .whitespaces))
        shipment.contact = contact
        shipment.receivedDate = receivedDate ?? .now
        shipment.hasObligation = hasObligation
        shipment.obligationDetails = obligationDetails
        shipment.deadline = hasObligation ? deadline : nil
        shipment.notes = notes
        modelContext.insert(shipment)
        dismiss()
    }
}
