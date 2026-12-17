import SwiftUI
import SwiftData

private enum ProductBadgeDialog: String, Identifiable {
    case new
    case gift
    case review
    case opened

    var id: String { rawValue }
}

struct ProductBadgesStack: View {
    @Bindable var product: Product
    @Query private var customBadges: [CustomBadge]
    @State private var dialog: ProductBadgeDialog?

    private var activeCustomBadges: [CustomBadge] {
        customBadges.filter { product.customBadgeIDs.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 8) {
            if product.isNew {
                badgeButton(icon: "star.fill", color: .appNewGreen, label: "Новое", active: true) {
                    dialog = .new
                }
            }
            badgeButton(
                icon: product.isFavorite ? "heart.fill" : "heart",
                color: .appOrchid,
                label: "Любимое",
                active: product.isFavorite
            ) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                    product.isFavorite.toggle()
                }
                Haptics.soft()
            }
            badgeButton(
                icon: product.isBrandGift ? "gift.fill" : "gift",
                color: .appViolet,
                label: "Подарок от бренда",
                active: product.isBrandGift
            ) {
                dialog = .gift
            }
            badgeButton(
                icon: product.needsReview ? "video.fill" : "video",
                color: .appInk,
                label: "Сделать обзор",
                active: product.needsReview
            ) {
                dialog = .review
            }
            badgeButton(
                icon: product.isOpened ? "seal.fill" : "seal",
                color: product.isOpened ? .appViolet : .appSecondary,
                label: product.isOpened ? "Вскрыто" : "Не вскрыто",
                active: product.isOpened
            ) {
                dialog = .opened
            }
            ForEach(activeCustomBadges) { badge in
                badgeButton(icon: badge.systemImage, color: .appViolet, label: badge.title, active: true) {
                    product.customBadgeIDs.removeAll { $0 == badge.id }
                }
            }
        }
        .alert(dialogTitle, isPresented: dialogIsPresented) {
            dialogButtons
        } message: {
            Text(dialogMessage)
        }
    }

    private var dialogIsPresented: Binding<Bool> {
        Binding(
            get: { dialog != nil },
            set: { if !$0 { dialog = nil } }
        )
    }

    private var dialogTitle: String {
        switch dialog {
        case .new: "Новое"
        case .gift: "Подарок от бренда"
        case .review: "Сделать обзор"
        case .opened: product.isOpened ? "Вскрыто" : "Не вскрыто"
        case nil: ""
        }
    }

    private var dialogMessage: String {
        switch dialog {
        case .new:
            return "Зелёная звезда отображается 7 дней после добавления карточки — до \(product.newUntil.ruLong)."
        case .gift:
            return "Средство получено от бренда. Это независимая отметка, её можно снять в любой момент."
        case .review:
            return "Отметка помогает найти средства, для которых вы планируете подготовить обзор."
        case .opened:
            if let date = product.openingDate {
                return "Дата вскрытия: \(date.ruLong). Её можно изменить в разделе сроков."
            }
            return "При отметке вскрытия приложение запишет сегодняшнюю дату и переведёт средство в статус «Открыто»."
        case nil:
            return ""
        }
    }

    @ViewBuilder
    private var dialogButtons: some View {
        switch dialog {
        case .new:
            Button("Понятно") { dialog = nil }
        case .gift:
            Button(product.isBrandGift ? "Снять значок" : "Поставить значок") {
                product.isBrandGift.toggle()
                dialog = nil
            }
            Button("Отмена", role: .cancel) { dialog = nil }
        case .review:
            Button(product.needsReview ? "Снять значок" : "Поставить значок") {
                product.needsReview.toggle()
                dialog = nil
            }
            Button("Отмена", role: .cancel) { dialog = nil }
        case .opened:
            Button(product.isOpened ? "Отметить как не вскрыто" : "Отметить вскрытие") {
                product.setOpened(!product.isOpened)
                dialog = nil
            }
            Button("Отмена", role: .cancel) { dialog = nil }
        case nil:
            EmptyView()
        }
    }

    private func badgeButton(
        icon: String,
        color: Color,
        label: String,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .symbolEffect(.bounce, value: active)
                .foregroundStyle(active ? color : Color.appSecondary.opacity(0.65))
                .frame(width: 34, height: 34)
                .background(Color.appPaper.opacity(0.94), in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(active ? "Да" : "Нет")
    }
}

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
                Text("До 3 личных признаков. Встроенные значки не входят в лимит. В тестовой версии функция доступна без оплаты.")
                    .font(.app(size: 13))
                    .foregroundStyle(Color.appSecondary)
            }

            Section("Свои значки · PRO") {
                ForEach(badges) { badge in
                    Toggle(isOn: binding(for: badge)) {
                        Label(badge.title, systemImage: badge.systemImage)
                    }
                }
                if badges.count < 3 {
                    Button {
                        showsAdd = true
                    } label: {
                        Label("Добавить значок · осталось \(3 - badges.count)", systemImage: "plus")
                    }
                }
            }

            Section {
                Text("После отключения Pro созданные значки должны остаться доступными для просмотра. Оплата и подписка в этой тестовой версии не подключены.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Свои значки")
        .alert("Новый значок", isPresented: $showsAdd) {
            TextField("Название", text: $title)
            Button("Добавить") { addBadge() }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Отмена", role: .cancel) { title = "" }
        } message: {
            Text("Например, «Взять в поездку».")
        }
        .toolbar {
            ToolbarItem(placement: .bottomBar) {
                Picker("Символ нового значка", selection: $selectedSymbol) {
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
