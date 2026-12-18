import SwiftUI

struct OptionalDatePicker: View {
    let title: String
    @Binding var date: Date?

    private var enabled: Binding<Bool> {
        Binding(
            get: { date != nil },
            set: { isOn in
                date = isOn ? (date ?? .now) : nil
            }
        )
    }

    var body: some View {
        // QA N1: InkToggleStyle не рисует подпись — ставим её рядом сами.
        HStack(spacing: 12) {
            Text(title).font(.app(size: 15)).foregroundStyle(Color.bloomInk)
            Spacer(minLength: 8)
            Toggle(title, isOn: enabled).toggleStyle(InkToggleStyle()).labelsHidden()
        }
        if date != nil {
            DatePicker(
                "Дата",
                selection: Binding(
                    get: { date ?? .now },
                    set: { date = $0 }
                ),
                displayedComponents: .date
            )
            .labelsHidden()
            .tint(Color.bloomInk)
            // Формат даты как везде в приложении, а не «18.12.2026».
            .environment(\.locale, Locale(identifier: "ru_RU"))
        }
    }
}

/// Строка даты в стиле карточки: название и «18 декабря 2026», по нажатию — календарь.
struct BloomDateRow: View {
    let title: String
    @Binding var date: Date?
    var empty = "Не указана"
    var allowsClear = true
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy) {
                    if date == nil { date = Calendar.current.startOfDay(for: .now) }
                    expanded.toggle()
                }
            } label: {
                BloomValueRow(title: title, value: date.map { $0.ruLong } ?? empty, chevronRotated: expanded)
            }
            .buttonStyle(.plain)
            if expanded {
                DatePicker(title, selection: Binding(get: { date ?? .now }, set: { date = $0 }), displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(Color.bloomInk)
                    .environment(\.locale, Locale(identifier: "ru_RU"))
                if allowsClear {
                    Button {
                        withAnimation(.snappy) { date = nil; expanded = false }
                    } label: {
                        Text("Убрать дату")
                            .font(.app(size: 13, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(Color.bloomCanvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.bottom, 12)
                }
            }
        }
    }
}
