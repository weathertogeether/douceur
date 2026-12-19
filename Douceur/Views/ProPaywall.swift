import SwiftUI

// MARK: - «Подробнее о Pro» в стиле приложения (StoreKit пока не подключён)

enum ProPlan: CaseIterable, Hashable {
    case month, year, lifetime

    var title: String {
        switch self {
        case .month: "Месяц"
        case .year: "Год"
        case .lifetime: "Навсегда"
        }
    }

    var price: String {
        switch self {
        case .month: "199 ₽"
        case .year: "1 490 ₽"
        case .lifetime: "3 990 ₽"
        }
    }

    var digits: String {
        switch self {
        case .month: "199"
        case .year: "1 490"
        case .lifetime: "3 990"
        }
    }

    var unit: String {
        switch self {
        case .month: "₽ в месяц"
        case .year: "₽ в год"
        case .lifetime: "₽ один раз"
        }
    }

    var note: String {
        switch self {
        case .month: "Отмена в любой момент"
        case .year: "124 ₽ в месяц, −38%"
        case .lifetime: "Один раз, без подписки"
        }
    }

    var cta: String {
        switch self {
        case .month: "Оформить за 199 ₽ в месяц"
        case .year: "Оформить за 1 490 ₽ в год"
        case .lifetime: "Купить навсегда за 3 990 ₽"
        }
    }
}

struct ProFeature: Identifiable {
    let id = UUID()
    let icon: String
    let palette: MarkPalette
    let title: String
    let text: String

    static let all: [ProFeature] = [
        ProFeature(icon: "bell.badge", palette: .peach, title: "Напоминания о сроках",
                   text: "Пуш за 3, 7, 14 или 30 дней — в удобное время"),
        ProFeature(icon: "infinity", palette: .violet, title: "Без ограничений",
                   text: "Сколько угодно средств, разделов и своих категорий"),
        ProFeature(icon: "chart.pie", palette: .mint, title: "Статистика",
                   text: "Итоги года и что вы используете чаще всего"),
        ProFeature(icon: "apps.iphone", palette: .sky, title: "Виджеты со Спуном",
                   text: "Сроки и любимое прямо на экране «Домой»"),
        ProFeature(icon: "icloud", palette: .blue, title: "iCloud и общая полка",
                   text: "На всех ваших устройствах и с близкими"),
        ProFeature(icon: "clock.arrow.circlepath", palette: .lavender, title: "История упаковок",
                   text: "Какая по счёту и на сколько хватило"),
        ProFeature(icon: "tag", palette: .pink, title: "Свои значки",
                   text: "Личные метки на карточках средств"),
    ]
}

/// Иконка возможности Pro: цветной символ на пастельном круге.
private struct FeatureIcon: View {
    let feature: ProFeature
    var size: CGFloat = 40
    var body: some View {
        Image(systemName: feature.icon)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(feature.palette.ink)
            .frame(width: size, height: size)
            .background(feature.palette.soft, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Нижний блок: чёрная кнопка покупки, «Восстановить покупки», условия и политика.
private struct ProPurchaseBar: View {
    let plan: ProPlan

    var body: some View {
        VStack(spacing: 10) {
            Button(plan.cta) {}
                .buttonStyle(BloomPrimaryButtonStyle())
                .contentTransition(.numericText())
            HStack(spacing: 0) {
                Button("Восстановить покупки") {}
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .frame(minHeight: 32)
                Text("  ·  ").font(.app(size: 13)).foregroundStyle(Color.bloomChevron)
                Button("Условия") {}
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .frame(minHeight: 32)
                Text("  ·  ").font(.app(size: 13)).foregroundStyle(Color.bloomChevron)
                Button("Конфиденциальность") {}
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .frame(minHeight: 32)
            }
            .buttonStyle(.plain)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 6)
        .background(
            LinearGradient(colors: [Color.bloomCanvas.opacity(0), Color.bloomCanvas, Color.bloomCanvas],
                           startPoint: .top, endPoint: .bottom)
        )
    }
}

private struct LimeTag: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.app(size: 11, weight: .bold))
            .foregroundStyle(Color.bloomLimeText)
            .padding(.horizontal, 8)
            .frame(height: 20)
            .background(Color.bloomLime, in: Capsule())
    }
}

private var autoRenewNote: some View {
    Text("Подписка продлевается автоматически, отменить можно в настройках Apple ID. Если Pro закончится, ничего не удалится — перестанут приходить только напоминания.")
        .font(.app(size: 12))
        .foregroundStyle(Color.bloomMuted)
        .fixedSize(horizontal: false, vertical: true)
}

// MARK: Экран Pro: вариант A, планы — плитками из варианта B

struct ProPaywallA: View {
    @Environment(\.dismiss) private var dismiss
    @State private var plan: ProPlan = .year

    var body: some View {
        ZStack(alignment: .bottom) {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Spacer()
                        RoundIconButton(systemName: "xmark", label: "Закрыть") { dismiss() }
                    }
                    .padding(.top, 4)

                    BloomTitle(title: "Douceur Pro",
                               subtitle: "Всё главное — бесплатно. Pro — для тех, кто ведёт коллекцию всерьёз.")
                        .padding(.top, 6)

                    ShaderTile(shader: .lilac, radius: 28, padding: 16) {
                        HStack(spacing: 14) {
                            MoodOrb(mood: .day, size: 58)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Спун").font(.app(size: 13, weight: .semibold)).foregroundStyle(Color(hex: 0x4B3F7A))
                                Text("С Pro я сам напомню тебе о сроках. Ничего не пропадёт.")
                                    .font(.app(size: 15, weight: .medium))
                                    .foregroundStyle(Color.bloomInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.top, 18)

                    Text("План").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.top, 24)
                    // Решение r14: плитки цен из варианта B — «Год» выше остальных, на ауре, с меткой «−38%».
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(ProPlan.allCases, id: \.self) { planTile($0) }
                    }
                    .padding(.top, 20)
                    Text(plan.note)
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                        .contentTransition(.opacity)

                    Text("Что даёт Pro").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.top, 26)
                    VStack(spacing: 0) {
                        ForEach(Array(ProFeature.all.enumerated()), id: \.element.id) { i, f in
                            if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 52) }
                            HStack(spacing: 12) {
                                FeatureIcon(feature: f, size: 40)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(f.title).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                    Text(f.text).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 10)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .bloomCardShadow()
                    .padding(.top, 10)

                    autoRenewNote.padding(.top, 14).padding(.horizontal, 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 170)
            }
            .scrollIndicators(.hidden)
            // Только для снимков: `-pro-scroll` — экран прокручен вниз.
            .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("-pro-scroll") ? .bottom : .top)
            ProPurchaseBar(plan: plan)
        }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func planTile(_ p: ProPlan) -> some View {
        let on = plan == p
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Button {
            Haptics.selection()
            withAnimation(.snappy) { plan = p }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(p.title).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 10)
                DotNumber(text: p.digits, size: 21, color: .bloomInk)
                Text(p.unit).font(.app(size: 12)).foregroundStyle(Color(hex: 0x4A4656))
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.top, 5)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: p == .year ? 136 : 118)
            .background {
                if p == .year { AuraBackground(style: .lilac).clipShape(shape) } else { shape.fill(Color.bloomCard) }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(on ? Color.bloomInk : Color.white.opacity(0.8), lineWidth: on ? 1.5 : 1))
            .overlay(alignment: .top) {
                if p == .year { LimeTag(text: "−38%").offset(y: -10) }
            }
            .bloomCardShadow()
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(p.title), \(p.price)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

}
