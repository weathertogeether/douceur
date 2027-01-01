import SwiftUI
import SwiftData

struct CustomBadgesView: View {
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CustomBadge.createdAt) private var badges: [CustomBadge]
    @State private var showsAdd = false
    @State private var title = ""
    @State private var selectedSymbol = "tag"

    private let symbols = ["tag", "sun.max", "airplane"]

    var body: some View {
        List {
            Section {
                Text(L("До 3 личных признаков. Встроенные значки не входят в лимит. В тестовой версии функция доступна без оплаты."))
                    .font(.app(size: 13))
                    .foregroundStyle(Color.appSecondary)
            }

            Section(L("Свои значки · PRO")) {
                ForEach(badges) { badge in
                    Toggle(isOn: binding(for: badge)) {
                        Label(badge.title, systemImage: badge.systemImage)
                    }
                }
                if badges.count < 3 {
                    Button {
                        showsAdd = true
                    } label: {
                        Label(L("Добавить значок · осталось \(3 - badges.count)"), systemImage: "plus")
                    }
                }
            }

            Section {
                Text(L("После отключения Pro созданные значки должны остаться доступными для просмотра. Оплата и подписка в этой тестовой версии не подключены."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(L("Свои значки"))
        .alert(L("Новый значок"), isPresented: $showsAdd) {
            TextField(L("Название"), text: $title)
            Button(L("Добавить")) { addBadge() }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button(L("Отмена"), role: .cancel) { title = "" }
        } message: {
            Text(L("Например, «Взять в поездку»."))
        }
        .toolbar {
            ToolbarItem(placement: .bottomBar) {
                Picker(L("Символ нового значка"), selection: $selectedSymbol) {
                    ForEach(symbols, id: \.self) { symbol in
                        Image(systemName: symbol).tag(symbol)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private func binding(for badge: CustomBadge) -> Binding<Bool> {
        Binding(
            get: { product.customBadgeIDs.contains(badge.id) },
            set: { isOn in
                if isOn {
                    if !product.customBadgeIDs.contains(badge.id) {
                        product.customBadgeIDs.append(badge.id)
                    }
                } else {
                    product.customBadgeIDs.removeAll { $0 == badge.id }
                }
            }
        )
    }

    private func addBadge() {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty, badges.count < 3 else { return }
        let badge = CustomBadge(title: cleanedTitle, systemImage: selectedSymbol)
        modelContext.insert(badge)
        product.customBadgeIDs.append(badge.id)
        title = ""
    }
}
