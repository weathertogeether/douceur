import SwiftUI

/// Честный экран Pro: что всегда бесплатно, что в Pro и что будет, если подписка закончится.
/// StoreKit пока не подключён — в тестовой версии всё доступно.
struct ProInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppBackground()
            Color.clear
                .overlay {
                    ArtImage(name: "pro-bg")
                        .scaledToFill()
                        .opacity(1)
                }
                .overlay(LinearGradient(colors: [.clear, Color.appPaper.opacity(0.92)], startPoint: UnitPoint(x: 0.5, y: 0.55), endPoint: .bottom))
                .clipped()
                .ignoresSafeArea()
                .accessibilityHidden(true)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color.appInk)
                                .frame(width: 40, height: 40)
                                .background(Color.appPaper, in: Circle())
                        }
                        .accessibilityLabel("Закрыть")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Douceur Pro")
                            .font(.app(size: 32, weight: .bold))
                            .foregroundStyle(Color.appInk)
                        Text("Для тех, кто ведёт коллекцию всерьёз.\nВсё главное в приложении остаётся бесплатным.")
                            .font(.app(size: 15))
                            .foregroundStyle(Color.appSecondary)
                        Label("Сейчас всё бесплатно. Ничего не списываем, а если Pro закончится, ваши данные останутся.", systemImage: "lock")
                            .font(.app(size: 13, weight: .medium))
                            .foregroundStyle(Color.appViolet)
                            .padding(.top, 4)
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        sectionTitle("Всегда бесплатно")
                        row("square.grid.2x2", "Стандартные разделы и подкатегории")
                        row("rosette", "Справочник брендов и свои бренды")
                        row("heart", "Любимое и независимые карточки")
                        row("calendar", "Даты, сроки годности и срок после вскрытия")
                        row("star", "Встроенные значки и показатели")
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("В Pro")
                        proCard(art: ["section-care-face", "section-makeup-face", "section-care-hair"],
                                title: "Свои разделы и подкатегории",
                                text: "Соберите полку под себя: «Подарки», «Для дома», «Пробники».")
                        proCard(art: ["onboarding-2"],
                                title: "Напоминания о сроках",
                                text: "Уведомление на телефон в день окончания или за 3, 7, 14, 30 дней — в удобное время. Сами даты и сроки бесплатны.")
                        proCard(art: [],
                                title: "Свои значки",
                                text: "Добавьте собственные метки к карточкам: например «Для отпуска» или «Закончить до зимы».",
                                badges: true)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Ваши данные в безопасности", systemImage: "lock")
                            .font(.app(size: 14, weight: .semibold))
                            .foregroundStyle(Color.appInk)
                        Text("Если Pro закончится, ничего не удалится. Свои разделы и значки останутся, даты и сроки — тоже. Перестанут приходить только уведомления о сроках.")
                            .font(.app(size: 13))
                            .foregroundStyle(Color.appSecondary)
                    }

                    VStack(spacing: 10) {
                        Text("Сейчас идёт тестирование: все функции Pro доступны бесплатно. Цена, пробный период и условия отмены будут показаны до любой оплаты. До этого мы ничего не списываем.")
                            .font(.app(size: 12))
                            .foregroundStyle(Color.appSecondary)
                            .multilineTextAlignment(.center)
                    }
                    HStack(spacing: 12) {
                        Image(systemName: "bell.badge")
                            .foregroundStyle(Color.appViolet)
                            .frame(width: 40, height: 40)
                            .background(Color.appLavender, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Пример напоминания")
                                .font(.app(size: 12, weight: .semibold))
                                .foregroundStyle(Color.appSecondary)
                            Text("Noni Energy Ampoule: срок через 7 дней")
                                .font(.app(size: 14, weight: .semibold))
                                .foregroundStyle(Color.appInk)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .appCard(radius: 22)

                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button { dismiss() } label: {
                Text("Понятно")
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Color.appInk, in: Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(alignment: .top) {
                LinearGradient(colors: [Color.appPaper.opacity(0), Color.appPaper], startPoint: .top, endPoint: .bottom)
                    .frame(height: 40)
                    .offset(y: -40)
                    .allowsHitTesting(false)
            }
            .background(Color.appPaper)
        }
    }

    private func proCard(art: [String], title: String, text: String, badges: Bool = false) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Group {
                if badges {
                    HStack(spacing: -8) {
                        ForEach(["airplane", "gift", "leaf"], id: \.self) { symbol in
                            Image(systemName: symbol)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.appViolet)
                                .frame(width: 36, height: 36)
                                .background(Color.appLavender, in: Circle())
                                .overlay(Circle().stroke(Color.appPaper, lineWidth: 2))
                        }
                    }
                    .frame(width: 112)
                } else if art.count > 1 {
                    ZStack {
                        ForEach(Array(art.enumerated()), id: \.offset) { index, name in
                            ArtImage(name: name)
                                .scaledToFit()
                                .frame(width: 64, height: 64)
                                .offset(x: CGFloat(index - 1) * 24, y: CGFloat(index % 2 == 0 ? 8 : -8))
                        }
                    }
                    .frame(width: 112, height: 88)
                } else {
                    ArtImage(name: art.first ?? "")
                        .scaledToFit()
                        .frame(width: 112, height: 88)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(Color.appInk)
                        .fixedSize(horizontal: false, vertical: true)
                    ProTag()
                }
                Text(text)
                    .font(.app(size: 13))
                    .foregroundStyle(Color.appSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .appCard(radius: 22)
        .accessibilityElement(children: .combine)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.app(size: 12, weight: .semibold))
            .foregroundStyle(Color.appSecondary)
            .padding(.bottom, 6)
    }

    private func row(_ icon: String, _ text: String, pro: Bool = false) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(pro ? Color.appViolet : Color.appSecondary)
                .frame(width: 26)
            Text(text)
                .font(.app(size: 15, weight: .semibold))
                .foregroundStyle(Color.appInk)
            Spacer()
        }
        .frame(minHeight: 40)
    }
}
