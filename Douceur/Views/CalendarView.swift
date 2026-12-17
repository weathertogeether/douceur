import SwiftUI
import SwiftData

struct CalendarView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DayNote.createdAt, order: .reverse) private var notes: [DayNote]
    @Query private var shipments: [BrandShipment]
    @State private var selectedDate: Date
    @State private var displayedMonth: Date
    @State private var showAdd = false

    init(initialDate: Date = .now) {
        _selectedDate = State(initialValue: initialDate)
        _displayedMonth = State(initialValue: initialDate)
    }

    private var selectedNotes: [DayNote] {
        notes.filter { $0.day.isSameDay(as: selectedDate) }
    }

    private var selectedShipments: [BrandShipment] {
        shipments.filter { $0.deadline?.isSameDay(as: selectedDate) == true }
    }

    private var monthDays: [Date?] {
        var calendar = Calendar.current
        calendar.locale = Locale(identifier: "ru_RU")
        calendar.firstWeekday = 2
        let components = calendar.dateComponents([.year, .month], from: displayedMonth)
        guard let start = calendar.date(from: components),
              let range = calendar.range(of: .day, in: .month, for: start) else { return [] }
        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let dates = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: start) }
        return Array(repeating: nil, count: leading) + dates.map(Optional.some)
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 16) {
                        HStack {
                            Button(action: { changeMonth(by: -1) }) {
                                Image(systemName: "chevron.left")
                            }
                            .accessibilityLabel("Предыдущий месяц")
                            Spacer()
                            Text(displayedMonth.monthTitle)
                                .font(.app(size: 18, weight: .semibold))
                            Spacer()
                            Button(action: { changeMonth(by: 1) }) {
                                Image(systemName: "chevron.right")
                            }
                            .accessibilityLabel("Следующий месяц")
                        }
                        .foregroundStyle(Color.appInk)
                        HStack {
                            ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) { day in
                                Text(day)
                                    .font(.app(size: 11, weight: .medium))
                                    .foregroundStyle(Color.appSecondary)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                            ForEach(Array(monthDays.enumerated()), id: \.offset) { _, date in
                                if let date {
                                    dayButton(date)
                                } else {
                                    Color.clear.frame(height: 43)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .appCard(radius: 25)

                    HStack {
                        Text(selectedDate.dayTitle)
                            .font(.app(size: 18, weight: .semibold))
                            .foregroundStyle(Color.appInk)
                        Spacer()
                        Button("Добавить", systemImage: "plus") { showAdd = true }
                            .font(.app(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, 2)

                    if selectedNotes.isEmpty && selectedShipments.isEmpty {
                        VStack(spacing: 10) {
                            ArtImage(name: "empty-calendar")
                                .scaledToFit()
                                .frame(height: 110)
                                .accessibilityHidden(true)
                            Text("На этот день записей нет")
                                .font(.app(size: 15, weight: .semibold))
                            Text("Добавьте заметку или план на день.")
                                .font(.app(size: 12))
                                .foregroundStyle(Color.appSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(28)
                        .appCard()
                    } else {
                        ForEach(selectedNotes) { note in
                            HStack(spacing: 12) {
                                Image(systemName: "note.text")
                                    .foregroundStyle(Color.appViolet)
                                Text(note.text)
                                    .font(.app(size: 14, weight: .medium))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Button(role: .destructive) {
                                    modelContext.delete(note)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .accessibilityLabel("Удалить запись")
                            }
                            .padding(16)
                            .appCard()
                        }
                        ForEach(selectedShipments) { shipment in
                            NavigationLink(destination: ShipmentDetailView(shipment: shipment)) {
                                HStack(spacing: 12) {
                                    Image(systemName: "shippingbox")
                                        .foregroundStyle(Color.appOrchid)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(shipment.brandName.isEmpty ? "Бренд" : shipment.brandName)
                                            .font(.app(size: 14, weight: .semibold))
                                        Text(shipment.status.title)
                                            .font(.app(size: 11))
                                            .foregroundStyle(Color.appSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(Color.appSecondary)
                                }
                                .padding(16)
                                .appCard()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
            }
        }
        .navigationTitle("Календарь")
        .navigationBarTitleDisplayMode(.inline)
        // Экран профиля без заголовка — системная кнопка называлась «Back». Своя — «Назад».
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CalendarBackButton()
            }
        }
        .sheet(isPresented: $showAdd) {
            AddNoteView(initialDate: selectedDate)
        }
    }

    private func dayButton(_ date: Date) -> some View {
        let selected = date.isSameDay(as: selectedDate)
        let hasEvents = notes.contains { $0.day.isSameDay(as: date) }
            || shipments.contains { $0.deadline?.isSameDay(as: date) == true }
        return Button {
            selectedDate = date
        } label: {
            VStack(spacing: 3) {
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(.app(size: 13, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? .white : Color.appInk)
                    .frame(width: 32, height: 32)
                    .background(selected ? Color.appInk : Color.clear, in: Circle())
                Circle()
                    .fill(hasEvents ? Color.appViolet : Color.clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 43)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.dayTitle)
    }

    private func changeMonth(by value: Int) {
        displayedMonth = Calendar.current.date(byAdding: .month, value: value, to: displayedMonth) ?? displayedMonth
    }
}

struct AddNoteView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var day: Date
    @State private var text = ""

    init(initialDate: Date) {
        _day = State(initialValue: initialDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Запись") {
                    DatePicker("День", selection: $day, displayedComponents: .date)
                    TextField("Заметка", text: $text, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Новая запись")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() {
        modelContext.insert(DayNote(day: day.dayKey, text: text.trimmingCharacters(in: .whitespacesAndNewlines)))
        dismiss()
    }
}

#Preview {
    NavigationStack {
        CalendarView()
    }
    .modelContainer(for: [DayNote.self, BrandShipment.self, Product.self], inMemory: true)
}

private struct CalendarBackButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
        }
        .accessibilityLabel("Назад")
    }
}
