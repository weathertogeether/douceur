import SwiftUI

/// Три коротких экрана при первом запуске. Показываются один раз; можно пропустить.
struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = 0

    private struct Page {
        let art: String
        let title: String
        let text: String
    }

    private let pages: [Page] = [
        Page(art: "onboarding-1",
             title: "Вся косметика — в одном месте",
             text: "Полка, бренды и любимое. Для карточки достаточно названия, остальное можно добавить позже."),
        Page(art: "onboarding-2",
             title: "Сроки годности под присмотром",
             text: "Укажите срок и дату вскрытия, и приложение напомнит заранее. Эта функция входит в Pro."),
        Page(art: "onboarding-3",
             title: "Любимое и честные оценки",
             text: "Отмечайте любимое, ставьте оценки от 1 до 5 и находите лучшее на своей полке.")
    ]

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Пропустить") { finish() }
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(Color.appSecondary)
                        .frame(minHeight: 44)
                        .opacity(page == pages.count - 1 ? 0 : 1)
                        .accessibilityHidden(page == pages.count - 1)
                }
                .padding(.horizontal, 24)

                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { index in
                        VStack(spacing: 22) {
                            ArtImage(name: pages[index].art)
                                .scaledToFit()
                                .frame(maxHeight: 340)
                                .accessibilityHidden(true)
                            VStack(spacing: 10) {
                                Text(pages[index].title)
                                    .font(.app(size: 30, weight: .bold))
                                    .foregroundStyle(Color.appInk)
                                    .multilineTextAlignment(.center)
                                Text(pages[index].text)
                                    .font(.app(size: 16))
                                    .foregroundStyle(Color.appSecondary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 28)
                            Spacer(minLength: 0)
                        }
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? Color.appViolet : Color.appDotEmpty.opacity(0.5))
                            .frame(width: index == page ? 22 : 8, height: 8)
                    }
                }
                .padding(.bottom, 18)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
                .accessibilityHidden(true)

                Button {
                    if page < pages.count - 1 {
                        Haptics.soft()
                        withAnimation { page += 1 }
                    } else {
                        finish()
                    }
                } label: {
                    Text(page < pages.count - 1 ? "Дальше" : "Начать")
                }
                .buttonStyle(AppPrimaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 18)
            }
        }
    }

    private func finish() {
        Haptics.success()
        UserDefaults.standard.set(true, forKey: "onboarding-seen")
        onFinish()
    }
}
