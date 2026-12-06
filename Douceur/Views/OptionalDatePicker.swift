import SwiftUI

/// Строка формы с опциональной датой: тумблер включает DatePicker.
struct OptionalDatePicker: View {
    let title: String
    @Binding var date: Date?
    @State private var enabled: Bool

    init(title: String, date: Binding<Date?>) {
        self.title = title
        self._date = date
        self._enabled = State(initialValue: date.wrappedValue != nil)
    }

    var body: some View {
        Toggle(title, isOn: $enabled)
            .onChange(of: enabled) { _, isOn in
                date = isOn ? (date ?? .now) : nil
            }
        if enabled {
            DatePicker(
                "Дата",
                selection: Binding(
                    get: { date ?? .now },
                    set: { date = $0 }
                ),
                displayedComponents: .date
            )
            .labelsHidden()
        }
    }
}
