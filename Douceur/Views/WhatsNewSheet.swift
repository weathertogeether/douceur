import SwiftUI

/// «Что нового»: один раз после обновления. Новым пользователям не показываем, у них есть знакомство.
struct WhatsNewSheet: View {
    /// Меняется, когда появляются новые строки.
    static let version = "1.2-33"
    static let key = "whats-new-seen"

    /// Показывать ли сейчас. Заодно запоминает версию, поэтому второй раз ответ будет «нет».
    static func claim(_ defaults: UserDefaults = .standard) -> Bool {
        let seen = defaults.string(forKey: key)
        defaults.set(version, forKey: key)
        return defaults.bool(forKey: "onboarding-seen") && seen != version
    }

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .center) {
                        BloomTitle(title: L("Что нового"))
                        Spacer(minLength: 8)
                        MoodOrb(mood: .day, size: 60, emotion: .wow, prop: SpoonProp.none)
                            .frame(width: 76, height: 70).accessibilityHidden(true)
                    }
                    row("icloud", .aqua, L("Копия полки в iCloud"), L("Полка с фото и оценками сохраняется сама, раз в день. Вернуть её на новом телефоне можно в профиле, в разделе «Копия в iCloud»."))
                    row("square.grid.2x2", .lavender, L("Виджет «Ближайший срок»"), L("Добавьте его на экран «Домой»: он покажет, у какого средства срок подходит раньше всех. Виджет входит в Pro."))
                    row("magnifyingglass", .mint, L("Фото из интернета"), L("Нажмите на камеру у фото и выберите «Найти в интернете». Там же можно убрать фон."))
                    row("link", .gold, L("Средство по ссылке из магазина"), L("При добавлении вставьте ссылку из «Золотого Яблока», «Летуаль» или Sephora: название, бренд и фото подставятся со страницы."))
                }
                .padding(.horizontal, 24)
                .padding(.top, 32)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            Button(L("Понятно")) { dismiss() }.buttonStyle(BloomPrimaryButtonStyle())
                .padding(.horizontal, 24).padding(.vertical, 12)
        }
        .background { BloomBackground() }
        .presentationDragIndicator(.visible)
    }

    private func row(_ icon: String, _ tint: BloomTint, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            SoftIcon(systemName: icon, tint: tint, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text(text).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
