import SwiftUI

struct OptionalDatePicker: View {
    let title: String
    @Binding var date: Date?
    /// Покупка и вскрытие — только в прошлом; срок годности — любая дата.
    var upTo: Date? = nil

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
            BloomCompactDatePicker(title: title, selection: Binding(get: { date ?? .now }, set: { date = $0 }), upTo: upTo)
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
                // QA X2: раскрыть — только посмотреть; дату ставит выбор дня в календаре.
                withAnimation(.snappy) { expanded.toggle() }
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

/// Компактный выбор даты с подписью в формате приложения («19 дек. 2026»).
/// 1.2 (19): раньше поверх лежал почти прозрачный системный DatePicker — на устройстве нажатие
/// до него не доходило, и дату нельзя было поменять. Теперь капсула — обычная кнопка,
/// календарь открывается в отдельном листе.
struct BloomCompactDatePicker: View {
    let title: String
    @Binding var selection: Date
    var range: ClosedRange<Date>? = nil
    var upTo: Date? = nil
    /// Дата ещё не выбрана: вместо неё — эта подпись («Выбрать дату»), дату ставит только «Готово» в календаре.
    var emptyTitle: String? = nil
    /// «Готово» неактивно, пока день не выбран: срок годности сами не подставляем.
    var requiresPick = false
    @State private var showsCalendar = false

    var body: some View {
        Button { showsCalendar = true } label: {
            Text(emptyTitle ?? BloomFormat.dayMonthShortYear(selection))
                .font(.app(size: 15, weight: emptyTitle == nil ? .regular : .semibold))
                .foregroundStyle(Color.bloomInk)
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .background(Color.bloomCanvas, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(emptyTitle ?? BloomFormat.dayMonthYear(selection))
        .accessibilityHint("Открывает календарь")
        .accessibilityIdentifier("date-capsule")
        .sheet(isPresented: $showsCalendar) {
            DateSheet(title: title, selection: $selection, range: range, upTo: upTo, requiresPick: requiresPick)
        }
    }
}

/// Лист с календарём: выбор любой допустимой даты и «Готово».
struct DateSheet: View {
    let title: String
    @Binding var selection: Date
    var range: ClosedRange<Date>?
    var upTo: Date?
    var requiresPick = false
    @Environment(\.dismiss) private var dismiss
    @State private var draft = Date()
    @State private var isReady = false
    @State private var picked = false

    private var canFinish: Bool { !requiresPick || picked }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .lineLimit(2)
                Spacer()
                // QA run 8, B6: быстрый выбор «Сегодня» — одно касание вместо календаря.
                if todayAllowed {
                    Button {
                        selection = Calendar.current.startOfDay(for: .now)
                        dismiss()
                    } label: {
                        Text("Сегодня")
                            .font(.app(size: 15, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 36)
                            .background(Color.bloomCanvas, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                }
                Button("Готово") {
                    selection = draft
                    dismiss()
                }
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(canFinish ? Color.bloomInk : Color.bloomChevron)
                .frame(minHeight: 44)
                .disabled(!canFinish)
                .accessibilityHint(canFinish ? "" : "Сначала выберите день")
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            picker
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(Color.bloomInk)
                .environment(\.locale, Locale(identifier: "ru_RU"))
                .padding(.horizontal, 12)
            Spacer(minLength: 0)
        }
        .onAppear {
            draft = selection
            // Первая подстановка даты выбором не считается.
            DispatchQueue.main.async { isReady = true }
        }
        .onChange(of: draft) { _, _ in if isReady { picked = true } }
        .presentationDetents([.height(470), .large])
        .presentationDragIndicator(.visible)
    }

    private var todayAllowed: Bool {
        let today = Calendar.current.startOfDay(for: .now)
        if let range { return range.contains(today) || range.contains(.now) }
        return true
    }

    @ViewBuilder private var picker: some View {
        if let upTo {
            DatePicker(title, selection: $draft, in: ...max(upTo, draft), displayedComponents: .date)
        } else if let range {
            DatePicker(title, selection: $draft, in: range, displayedComponents: .date)
        } else {
            DatePicker(title, selection: $draft, displayedComponents: .date)
        }
    }
}
