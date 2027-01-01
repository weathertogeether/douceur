import SwiftUI
import SwiftData

/// Календарь (макет r10): месяц с метками и список выбранного дня.
/// Метки: сиреневое кольцо — кончается срок средства, лаймовая точка — «Использовала»,
/// маленький карандаш — есть заметка. Сегодня — тонкое кольцо, выбранный день — мягкая сиреневая заливка.
struct CalendarView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DayNote.createdAt, order: .reverse) private var notes: [DayNote]
    @Query private var products: [Product]
    @State private var selectedDate: Date
    @State private var displayedMonth: Date
    @State private var showsMonthPicker = false
    @State private var showAdd = false
    @State private var showsMarkUsed = false
    /// Заметка, открытая на правку нажатием.
    @State private var editingNote: DayNote?
    /// Заметка, которую просят удалить (с подтверждением).
    @State private var noteToDelete: DayNote?

    private static let lilac = Color(light: 0xC9B6FF, dark: 0xA98BFF)

    init(initialDate: Date = .now) {
        var start = initialDate
        // Только для снимков: `-calendar-day N` — выбрать день через N дней от сегодня.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-calendar-day"), i + 1 < args.count, let n = Int(args[i + 1]) {
            start = Calendar.current.date(byAdding: .day, value: n, to: .now) ?? start
        }
        _selectedDate = State(initialValue: start)
        _displayedMonth = State(initialValue: start)
    }

    // MARK: События дня

    private var onShelf: [Product] { products.filter { $0.state.isActive } }

    private func expiring(on date: Date) -> [Product] {
        onShelf.filter { $0.effectiveExpiry?.isSameDay(as: date) == true }
    }
    private func used(on date: Date) -> [Product] {
        products.filter { $0.wasUsed(on: date) }.sorted { $0.displayName < $1.displayName }
    }
    private func notes(on date: Date) -> [DayNote] { notes.filter { $0.day.isSameDay(as: date) } }

    private var monthDays: [Date?] {
        var calendar = Calendar.current
        calendar.locale = AppLocale.current
        calendar.firstWeekday = 2
        let components = calendar.dateComponents([.year, .month], from: displayedMonth)
        guard let start = calendar.date(from: components),
              let range = calendar.range(of: .day, in: .month, for: start) else { return [] }
        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let dates = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: start) }
        return Array(repeating: nil, count: leading) + dates.map(Optional.some)
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismiss() }
                    Spacer()
                }
                .padding(.top, 4)
                Text(L("Календарь"))
                    .font(.app(size: 34, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 14)

                monthCard.padding(.top, 18)

                dayHeader.padding(.top, 26).id("day")
                dayContent.padding(.top, 12)
                if canMarkUsed { markUsedButton.padding(.top, 14) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BloomInsets.tabBar)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            // Только для снимков: `-calendar-scroll` — прокрутить к списку дня.
            if ProcessInfo.processInfo.arguments.contains("-calendar-scroll") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { proxy.scrollTo("day", anchor: .top) }
            }
        }
        }
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        // QA run 9, B4: плашка «Отменить» в календаре — сверху, не на галочках списка дня.
        .onAppear { UndoCenter.shared.calendarScreens += 1 }
        .onDisappear { UndoCenter.shared.calendarScreens = max(UndoCenter.shared.calendarScreens - 1, 0) }
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showsMarkUsed) { DayUsageSheet(date: selectedDate, products: markable) }
        .sheet(isPresented: $showsMonthPicker) {
            MonthYearPicker(month: displayedMonth) { month in
                withAnimation(.snappy) { displayedMonth = month }
            } onToday: {
                withAnimation(.snappy) { displayedMonth = .now; selectedDate = .now }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddNoteView(initialDate: selectedDate)
        }
        .sheet(item: $editingNote) { note in
            AddNoteView(note: note)
        }
        // Только для снимков: `-calendar-edit-note` — открыть первую заметку выбранного дня.
        .task {
            if ProcessInfo.processInfo.arguments.contains("-calendar-edit-note") {
                try? await Task.sleep(for: .milliseconds(900))
                editingNote = notes(on: selectedDate).first ?? notes.first
            }
        }
        .confirmationDialog(L("Удалить заметку?"),
                            isPresented: Binding(get: { noteToDelete != nil }, set: { if !$0 { noteToDelete = nil } }),
                            titleVisibility: .visible) {
            Button(L("Удалить"), role: .destructive) {
                if let note = noteToDelete { modelContext.delete(note); try? modelContext.save() }
                noteToDelete = nil
                Haptics.warning()
            }
            Button(L("Отмена"), role: .cancel) { noteToDelete = nil }
        }
    }

    // MARK: Месяц

    private var monthCard: some View {
        VStack(spacing: 12) {
            HStack {
                // Сборка 22: нажатие на месяц — выбор месяца и года сразу, без листания по одному.
                Button { showsMonthPicker = true } label: {
                    HStack(spacing: 4) {
                        Text(Self.monthName(displayedMonth))
                            .font(.app(size: 17, weight: .semibold))
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(Color.bloomInk)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("\(Self.monthName(displayedMonth)), выбрать месяц и год"))
                .accessibilityIdentifier("calendar-month-title")
                Spacer()
                monthArrow("chevron.left", label: L("Предыдущий месяц")) { changeMonth(by: -1) }
                monthArrow("chevron.right", label: L("Следующий месяц")) { changeMonth(by: 1) }
            }
            HStack(spacing: 0) {
                ForEach([L("пн"), L("вт"), L("ср"), L("чт"), L("пт"), L("сб"), L("вс")], id: \.self) { day in
                    Text(day)
                        .font(.app(size: 12, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(Array(monthDays.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(date)
                    } else {
                        Color.clear.frame(height: 50)
                    }
                }
            }
            legend.padding(.top, 2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 16)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private func monthArrow(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .frame(width: 36, height: 36)
                .background(Color.bloomCanvas, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func dayCell(_ date: Date) -> some View {
        let selected = date.isSameDay(as: selectedDate)
        let today = date.isSameDay(as: .now)
        let expires = !expiring(on: date).isEmpty
        let wasUsed = !used(on: date).isEmpty
        let hasNote = !notes(on: date).isEmpty
        return Button {
            withAnimation(.snappy) { selectedDate = date }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 3) {
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(.app(size: 15, weight: selected || today ? .semibold : .regular))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 34, height: 34)
                    .background {
                        if selected { Circle().fill(BloomTint.lavender.soft) }
                    }
                    .overlay {
                        if expires { Circle().strokeBorder(Self.lilac, lineWidth: 1.6) }
                        else if today { Circle().strokeBorder(Color.bloomInk, lineWidth: 1.2) }
                    }
                    .overlay(alignment: .bottom) {
                        if today && expires {
                            Capsule().fill(Color.bloomInk).frame(width: 10, height: 2).offset(y: 5)
                        }
                    }
                HStack(spacing: 3) {
                    if wasUsed { Circle().fill(Color(light: 0x93E2BF, dark: 0x93E2BF)).frame(width: 6, height: 6) }
                    if hasNote {
                        Image(systemName: "pencil")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(Color.bloomMuted)
                    }
                }
                .frame(height: 8)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayAccessibility(date, expires: expires, used: wasUsed, note: hasNote))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func dayAccessibility(_ date: Date, expires: Bool, used: Bool, note: Bool) -> String {
        var parts = [date.dayTitle]
        if date.isSameDay(as: .now) { parts.append(L("сегодня")) }
        if expires { parts.append(L("кончается срок")) }
        if used { parts.append(L("использовали")) }
        if note { parts.append(L("есть заметка")) }
        return parts.joined(separator: ", ")
    }

    /// Легенда одной строкой.
    private var legend: some View {
        HStack(spacing: 12) {
            HStack(spacing: 5) {
                Circle().strokeBorder(Self.lilac, lineWidth: 1.6).frame(width: 10, height: 10)
                Text(L("срок"))
            }
            HStack(spacing: 5) {
                Circle().fill(Color(light: 0x93E2BF, dark: 0x93E2BF)).frame(width: 7, height: 7)
                Text(L("использовали"))
            }
            HStack(spacing: 4) {
                Image(systemName: "pencil").accessibilityHidden(true).font(.system(size: 9, weight: .bold))
                Text(L("заметка"))
            }
            Spacer(minLength: 0)
        }
        .font(.app(size: 12, weight: .medium))
        .foregroundStyle(Color.bloomMuted)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    // MARK: День

    private var dayHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text(selectedDate.isSameDay(as: .now) ? L("Сегодня") : selectedDate.dayTitle)
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                if selectedDate.isSameDay(as: .now) {
                    Text(selectedDate.dayTitle).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                }
            }
            Spacer()
            Button { showAdd = true } label: {
                Label(L("Заметка"), systemImage: "plus")
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .bloomSurface(Capsule())
                    .bloomCardShadow()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Добавить заметку"))
        }
    }

    /// Что можно отметить в выбранный день: всё с полки и то, что закончилось позже этого дня.
    private var markable: [Product] {
        let day = Calendar.current.startOfDay(for: selectedDate)
        return products.filter { $0.state.isActive || $0.wasUsed(on: day) || ($0.finishedAt.map { $0 >= day } ?? false) }
            .sorted { $0.displayName.localizedCompare($1.displayName) == .orderedAscending }
    }

    /// Отмечаем сегодня и любой прошедший день, будущее нельзя.
    private var canMarkUsed: Bool { selectedDate < DayClock.shared.today.addingTimeInterval(86_400) && !markable.isEmpty }

    private var markUsedButton: some View {
        Button { showsMarkUsed = true } label: {
            Label(L("Отметить средства"), systemImage: "checkmark")
                .font(.app(size: 15, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .frame(maxWidth: .infinity, minHeight: 48)
                .bloomSurface(Capsule())
                .bloomCardShadow()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("calendar-mark-used")
    }

    @ViewBuilder private var dayContent: some View {
        let exp = expiring(on: selectedDate)
        let use = used(on: selectedDate)
        let dayNotes = notes(on: selectedDate)
        if exp.isEmpty && use.isEmpty && dayNotes.isEmpty {
            emptyDay
        } else {
            VStack(alignment: .leading, spacing: 18) {
                if !exp.isEmpty {
                    group(L("Кончается срок")) {
                        ForEach(Array(exp.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { line }
                            NavigationLink { ProductDetailView(product: p) } label: {
                                productRow(p) {
                                    Text(L("срок")).font(.app(size: 13, weight: .medium))
                                        .foregroundStyle(Color.bloomLavenderInk)
                                        .padding(.horizontal, 10).frame(height: 26)
                                        .background(BloomTint.lavender.soft, in: Capsule())
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if !use.isEmpty {
                    group(L("Использовали")) {
                        ForEach(Array(use.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { line }
                            HStack(spacing: 8) {
                                NavigationLink { ProductDetailView(product: p) } label: {
                                    productRow(p) { EmptyView() }
                                }
                                .buttonStyle(.plain)
                                // Решение основательницы: отметку можно снять одной кнопкой (без долгого нажатия).
                                Button {
                                    withAnimation(.snappy) { p.unmarkUsedWithUndo(on: selectedDate) }
                                    try? modelContext.save()
                                    Haptics.selection()
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Color.bloomAccentText)
                                        .frame(width: 30, height: 30)
                                        .background(Color.bloomAccent, in: Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L("Снять отметку: \(p.displayName)"))
                            }
                        }
                    }
                }
                if !dayNotes.isEmpty {
                    group(L("Заметки")) {
                        ForEach(Array(dayNotes.enumerated()), id: \.element.id) { i, note in
                            if i > 0 { line }
                            HStack(alignment: .top, spacing: 8) {
                                // Нажатие — правка заметки.
                                Button { editingNote = note } label: {
                                    HStack(alignment: .top, spacing: 12) {
                                        SoftIcon(systemName: "square.and.pencil", tint: .aqua, size: 36)
                                        Text(note.text)
                                            .font(.app(size: 15))
                                            .foregroundStyle(Color.bloomInk)
                                            .multilineTextAlignment(.leading)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .padding(.top, 7)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint(L("Изменить заметку"))
                                Button { noteToDelete = note } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(Color.bloomMuted)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L("Удалить заметку"))
                            }
                            .padding(.vertical, 6)
                        }
                    }
                }
            }
        }
    }

    private var line: some View { Rectangle().fill(Color.bloomLine).frame(height: 1) }

    private func group<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                .padding(.leading, 4)
            VStack(spacing: 0) { content() }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .bloomCardShadow()
        }
    }

    private func productRow<Trailing: View>(_ p: Product, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 12) {
            ProductThumb(product: p, size: CGSize(width: 44, height: 44), radius: 14)
            VStack(alignment: .leading, spacing: 1) {
                Text(p.displayName).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(1)
                if !p.brand.isEmpty {
                    Text(p.brand).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .frame(minHeight: 64)
        .contentShape(Rectangle())
    }

    /// Пустой день: маленький Спун и его реплика на «ты»; остальной текст — на «вы».
    private var emptyDay: some View {
        HStack(alignment: .center, spacing: 12) {
            MoodOrb(mood: .evening, size: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(selectedDate < Calendar.current.startOfDay(for: .now)
                     ? L("Тут тихо. Значит, полка отдыхала вместе с тобой")
                     : L("Пока ничего не запланировано. Я присмотрю"))
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Спун")).font(.app(size: 12, weight: .medium)).foregroundStyle(Color.bloomMuted)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
        .accessibilityElement(children: .combine)
    }

    /// «Декабрь 2026» — именительный падеж, без «г.».
    private static func monthName(_ date: Date) -> String {
        let f = AppLocale.dateFormatter(ru: "LLLL yyyy", template: "LLLLyyyy")
        let s = f.string(from: date)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private func changeMonth(by value: Int) {
        withAnimation(.snappy) {
            displayedMonth = Calendar.current.date(byAdding: .month, value: value, to: displayedMonth) ?? displayedMonth
        }
    }
}

/// «Чем пользовались» в выбранный день: список с галочками, изменения сохраняет «Готово».
struct DayUsageSheet: View {
    let date: Date
    let products: [Product]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BloomSheetHeader(title: L("Чем пользовались"), onCancel: { dismiss() }, onDone: save)
            Text(date.isSameDay(as: .now) ? L("Сегодня") : date.dayTitle)
                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                .padding(.top, 4)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(products.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                        row(p)
                    }
                }
                .padding(.horizontal, 16)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.vertical, 16)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .background { BloomBackground() }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear { picked = Set(products.filter { $0.wasUsed(on: date) }.map(\.uid)) }
    }

    private func row(_ p: Product) -> some View {
        let isOn = picked.contains(p.uid)
        return Button {
            if isOn { picked.remove(p.uid) } else { picked.insert(p.uid) }
            Haptics.selection()
        } label: {
            HStack(spacing: 12) {
                ProductThumb(product: p, size: CGSize(width: 44, height: 44), radius: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(p.displayName).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk).lineLimit(2)
                    // Отметка закрытого средства вскрывает его, об этом говорим заранее.
                    Text(p.usageWillOpen(on: date) && isOn ? L("Будет открыто этим днём") : (p.brand.isEmpty ? p.typeTitle : p.brand))
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24))
                    .foregroundStyle(isOn ? Color.bloomInk : Color.bloomChevron)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func save() {
        // Сегодняшняя отметка хранит время, прошедшая только день.
        let moment = date.isSameDay(as: .now) ? Date.now : Calendar.current.startOfDay(for: date)
        for p in products where picked.contains(p.uid) != p.wasUsed(on: date) {
            if picked.contains(p.uid) { p.markUsed(moment) } else { p.unmarkUsed(on: date) }
        }
        try? modelContext.save()
        ExpiryReminders.shared.scheduleSoon(context: modelContext)
        Haptics.soft()
        dismiss()
    }
}

/// Выбор месяца и года (сборка 22): год стрелками, месяцы сеткой 3 × 4, «Сегодня».
struct MonthYearPicker: View {
    let month: Date
    var onPick: (Date) -> Void
    var onToday: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int = Calendar.current.component(.year, from: .now)

    private static let names = [L("янв"), L("фев"), L("мар"), L("апр"), L("май"), L("июн"), L("июл"), L("авг"), L("сен"), L("окт"), L("ноя"), L("дек")]
    private static let fullNames = [L("январь"), L("февраль"), L("март"), L("апрель"), L("май"), L("июнь"),
                                    L("июль"), L("август"), L("сентябрь"), L("октябрь"), L("ноябрь"), L("декабрь")]

    var body: some View {
        let cal = Calendar.current
        let shownMonth = cal.component(.month, from: month), shownYear = cal.component(.year, from: month)
        let nowMonth = cal.component(.month, from: .now), nowYear = cal.component(.year, from: .now)
        VStack(spacing: 18) {
            HStack {
                Button { onToday(); dismiss() } label: {
                    Text(L("Сегодня")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.horizontal, 16).frame(height: 40)
                        .background(Color.bloomCanvas, in: Capsule())
                }
                .buttonStyle(.plain)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.bloomInk)
                        .frame(width: 40, height: 40).background(Color.bloomCanvas, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Закрыть"))
            }
            HStack {
                yearArrow("chevron.left", label: L("Предыдущий год")) { year -= 1 }
                Spacer()
                Text(String(year)).font(.display(size: 28)).foregroundStyle(Color.bloomInk)
                    .accessibilityIdentifier("picker-year")
                Spacer()
                yearArrow("chevron.right", label: L("Следующий год")) { year += 1 }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(1...12, id: \.self) { m in
                    let selected = m == shownMonth && year == shownYear
                    let current = m == nowMonth && year == nowYear
                    Button {
                        if let date = cal.date(from: DateComponents(year: year, month: m, day: 1)) { onPick(date) }
                        UISelectionFeedbackGenerator().selectionChanged()
                        dismiss()
                    } label: {
                        Text(Self.names[m - 1])
                            .font(.app(size: 15, weight: selected || current ? .semibold : .regular))
                            .foregroundStyle(selected ? Color.bloomOnInk : Color.bloomInk)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(selected ? Color.bloomInk : Color.bloomCanvas,
                                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay {
                                if current && !selected {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.bloomInk, lineWidth: 1.2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Self.fullNames[m - 1] + " " + String(year))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .background(Color.bloomCard.ignoresSafeArea())
        .presentationDetents([.height(430)])
        .presentationCornerRadius(32)
        .presentationDragIndicator(.visible)
        .onAppear { year = Calendar.current.component(.year, from: month) }
    }

    private func yearArrow(_ name: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .frame(width: 44, height: 44).background(Color.bloomCanvas, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct AddNoteView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var day: Date
    @State private var text = ""
    @State private var confirmsDelete = false
    /// Правка существующей заметки; nil — новая.
    private let note: DayNote?

    init(initialDate: Date) {
        _day = State(initialValue: initialDate)
        note = nil
    }

    init(note: DayNote) {
        _day = State(initialValue: note.day)
        _text = State(initialValue: note.text)
        self.note = note
    }

    private var dayBinding: Binding<Date?> {
        Binding(get: { day }, set: { if let d = $0 { day = d } })
    }
    private var canSave: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// QA V9: лист заметки в стиле приложения, дата «19 декабря 2026».
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BloomSheetHeader(title: note == nil ? L("Новая запись") : L("Заметка"),
                                 doneTitle: L("Сохранить"), doneDisabled: !canSave) { save() }

                BloomFormSection(title: L("Запись")) {
                    BloomDateRow(title: L("День"), date: dayBinding, allowsClear: false)
                    BloomFormDivider()
                    BloomFormField(prompt: L("Заметка"), text: $text, multiline: true)
                }

                if note != nil {
                    Button {
                        Haptics.warning()
                        confirmsDelete = true
                    } label: {
                        Text(L("Удалить заметку"))
                            .font(.app(size: 15, weight: .semibold))
                            .foregroundStyle(Color.bloomExpText)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .bloomSurface(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 24)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { BloomBackground() }
        .presentationDragIndicator(.visible)
        .keyboardDoneBar()
        .confirmationDialog(L("Удалить заметку?"), isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button(L("Удалить"), role: .destructive) {
                if let note { modelContext.delete(note); try? modelContext.save() }
                dismiss()
            }
            Button(L("Отмена"), role: .cancel) {}
        }
    }

    /// QA run 9, неудобство 7: сохранённая заметка — с плашкой «Отменить».
    private func save() {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let context = modelContext
        if let note {
            let oldText = note.text, oldDay = note.day
            note.text = clean
            note.day = day.dayKey
            try? context.save()
            UndoCenter.shared.offer(L("Заметка изменена")) {
                note.text = oldText
                note.day = oldDay
                try? context.save()
            }
        } else {
            let created = DayNote(day: day.dayKey, text: clean)
            context.insert(created)
            try? context.save()
            UndoCenter.shared.offer(L("Заметка сохранена")) {
                context.delete(created)
                try? context.save()
            }
        }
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
        .accessibilityLabel(L("Назад"))
    }
}
