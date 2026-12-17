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
        Toggle(title, isOn: enabled).toggleStyle(InkToggleStyle())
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
        }
    }
}
