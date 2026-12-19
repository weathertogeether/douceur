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
            // Формат даты как везде в приложении: «19 дек. 2026».
            BloomCompactDatePicker(title: title, selection: Binding(get: { date ?? .now }, set: { date = $0 }))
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

/// Компактный выбор даты с подписью в формате приложения («19 дек. 2026»), а не системным «19 дек. 2026 г.».
/// Системный DatePicker лежит сверху почти прозрачным: нажатие открывает его обычный календарь.
struct BloomCompactDatePicker: View {
    let title: String
    @Binding var selection: Date
    var range: ClosedRange<Date>? = nil
    var upTo: Date? = nil

    var body: some View {
        Text(BloomFormat.dayMonthShortYear(selection))
            .font(.app(size: 15))
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .background(Color.bloomCanvas, in: Capsule())
            .overlay {
                picker
                    .labelsHidden()
                    .tint(Color.bloomInk)
                    .environment(\.locale, Locale(identifier: "ru_RU"))
                    .colorMultiply(.clear)
                    .opacity(0.02)
                    .accessibilityLabel(title)
            }
            .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var picker: some View {
        if let upTo {
            DatePicker(title, selection: $selection, in: ...upTo, displayedComponents: .date)
        } else if let range {
            DatePicker(title, selection: $selection, in: range, displayedComponents: .date)
        } else {
            DatePicker(title, selection: $selection, displayedComponents: .date)
        }
    }
}
