import SwiftUI
import StoreKit

// MARK: - Экран Pro в стиле приложения. Цены и покупка идут через StoreKit (ProStore).

/// Ссылки для экрана Pro и Профиля.
enum ProLinks {
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacy = URL(string: "https://weathertogeether.github.io/douceur/privacy/")!
}

extension ProPlan {
    /// Размер заголовков плиток тарифов: один на все три, по самому длинному названию,
    /// чтобы длинное слово не выглядело мельче соседних.
    static var titleSize: CGFloat {
        let longest = allCases.map(\.title.count).max() ?? 0
        return longest > 9 ? 13 : 15
    }
    var title: String {
        switch self {
        case .month: L("Месяц##тариф")
        case .year: L("Год##тариф")
        case .lifetime: L("Навсегда")
        }
    }

    /// Цены из макета. Показываются приглушёнными, пока App Store не отдал настоящие.
    var designDigits: String {
        switch self {
        case .month: "199"
        case .year: "1 490"
        case .lifetime: "3 990"
        }
    }

    var periodWord: String {
        switch self {
        case .month: L("в месяц")
        case .year: L("в год")
        case .lifetime: L("один раз")
        }
    }
}

struct ProFeature: Identifiable {
    let id = UUID()
    let icon: String
    let palette: MarkPalette
    let title: String
    let text: String
    /// Ещё не сделано: в списке стоит в конце с меткой «Скоро».
    var soon = false

    /// Сначала то, что уже работает, потом «Скоро».
    static let all: [ProFeature] = ready + upcoming

    static let ready: [ProFeature] = [
        ProFeature(icon: "bell.badge", palette: .aqua, title: L("Напоминания о сроках"),
                   text: L("Уведомление за 3, 7, 14 или 30 дней и ещё раз в день окончания, в удобное время")),
        ProFeature(icon: "infinity", palette: .lavender, title: L("Без ограничений"),
                   text: L("Сколько угодно средств, разделов и своих категорий")),
        ProFeature(icon: "square.stack.3d.up", palette: .mint, title: L("Свои подборки"),
                   text: L("Под образ, событие или спа-вечер, со своей обложкой. «Поездка» бесплатна всегда")),
        ProFeature(icon: "chart.pie", palette: .gold, title: L("Статистика"),
                   text: L("Итоги года и что вы используете чаще всего")),
        ProFeature(icon: "clock.arrow.circlepath", palette: .aqua, title: L("История упаковок"),
                   text: L("Какая по счёту и на сколько хватило")),
        ProFeature(icon: "tag", palette: .lavender, title: L("Свои значки"),
                   text: L("До \(R24NewBadgeSheet.limit) личных меток на карточках средств")),
    ]

    static let upcoming: [ProFeature] = [
        ProFeature(icon: "apps.iphone", palette: .lavender, title: L("Виджеты со Спуном"),
                   text: L("Сроки и любимое прямо на экране «Домой»"), soon: true),
        ProFeature(icon: "icloud", palette: .aqua, title: L("iCloud и общая полка"),
                   text: L("На всех ваших устройствах и с близкими"), soon: true),
    ]
}

/// Тексты цен для экрана Pro.
enum ProPriceText {
    private static let ru = AppLocale.current

    /// Число для плитки: «1 490», без валюты (её рисуем подписью ниже).
    static func digits(_ price: Decimal) -> String {
        price.formatted(.number.precision(.fractionLength(0...2)).locale(ru))
    }

    static func symbol(_ currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.locale = ru
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        return formatter.currencySymbol ?? currencyCode
    }

    /// Сумма в валюте товара; от ста и выше без копеек («124 ₽»).
    static func money(_ value: Decimal, like product: StoreProduct) -> String {
        value.formatted(product.priceFormatStyle.precision(.fractionLength(value >= 100 ? 0 : 2)))
    }

    /// «7 дней», «2 месяца».
    static func period(_ period: StoreProduct.SubscriptionPeriod) -> String {
        let n = period.value
        switch period.unit {
        case .day: return "\(n) \(BloomFormat.days(n))"
        case .week: return "\(n * 7) \(BloomFormat.days(n * 7))"
        case .month: return BloomFormat.counted(n, "месяц|месяца|месяцев")
        case .year: return BloomFormat.counted(n, "год|года|лет")
        @unknown default: return "\(n) \(BloomFormat.days(n))"
        }
    }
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

/// Нижний блок: чёрная кнопка покупки, пояснение про автопродление, «Восстановить покупки», условия и политика.
private struct ProPurchaseBar: View {
    var title: String
    var isWorking: Bool
    var isEnabled: Bool
    var notice: String?
    var disclosure: String
    var isRestoring: Bool
    var buy: () -> Void
    var restore: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 10) {
            if let notice {
                Text(notice)
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            Button(action: buy) {
                if isWorking {
                    ProgressView().tint(Color.bloomOnAction)
                } else {
                    Text(title).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 16)
                }
            }
            .buttonStyle(BloomPrimaryButtonStyle(dimsWhenDisabled: !isWorking))
            // Непрозрачная подложка: сквозь выключенную кнопку не должен читаться список под ней.
            .background(Color.bloomCanvas, in: Capsule())
            .disabled(!isEnabled || isWorking)
            .accessibilityLabel(isWorking ? L("Подождите") : title)
            .accessibilityIdentifier("pro-buy")
            Text(disclosure)
                .font(.app(size: 11))
                .foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            HStack(spacing: 0) {
                Button(action: restore) {
                    if isRestoring {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(L("Восстановить покупки"))
                    }
                }
                .font(.app(size: 13, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .frame(minHeight: 32)
                .disabled(isRestoring || isWorking)
                .accessibilityLabel(L("Восстановить покупки"))
                Text("  ·  ").font(.app(size: 13)).foregroundStyle(Color.bloomChevron)
                Button(L("Условия")) { openURL(ProLinks.terms) }
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .frame(minHeight: 32)
                Text("  ·  ").font(.app(size: 13)).foregroundStyle(Color.bloomChevron)
                Button(L("Конфиденциальность")) { openURL(ProLinks.privacy) }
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
            LinearGradient(stops: [.init(color: Color.bloomCanvas.opacity(0), location: 0),
                                   .init(color: Color.bloomCanvas, location: 0.1),
                                   .init(color: Color.bloomCanvas, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        )
    }
}

private struct AccentTag: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.app(size: 11, weight: .bold))
            .foregroundStyle(Color.bloomAccentText)
            .padding(.horizontal, 8)
            .frame(height: 20)
            .background(Color.bloomAccent, in: Capsule())
    }
}

private struct SoonTag: View {
    var body: some View {
        Text(L("Скоро"))
            .font(.app(size: 11, weight: .bold))
            .foregroundStyle(Color.bloomMuted)
            .padding(.horizontal, 8)
            .frame(height: 20)
            .background(Color.bloomCanvas, in: Capsule())
    }
}

// MARK: Экран Pro: вариант A, планы — плитками из варианта B

struct ProPaywallA: View {
    @Environment(\.dismiss) private var dismiss
    @State private var plan: ProPlan = .year
    @State private var notice: String?
    @State private var noticeID = 0

    private var store: ProStore { .shared }
    private var access: ProAccessState { .shared }

    // MARK: Что показываем по плану

    private func product(_ p: ProPlan) -> StoreProduct? { store.products[p] }

    /// Настоящей цены ещё нет: идёт загрузка или товар недоступен.
    private func isPlaceholder(_ p: ProPlan) -> Bool { product(p) == nil }

    private var isLoading: Bool { store.loadState == .idle || store.loadState == .loading }

    private func digits(_ p: ProPlan) -> String {
        product(p).map { ProPriceText.digits($0.price) } ?? p.designDigits
    }

    private func symbol(_ p: ProPlan) -> String {
        product(p).map { ProPriceText.symbol($0.priceFormatStyle.currencyCode) } ?? "₽"
    }

    /// Вне русского знак валюты стоит рядом с числом, как его пишет App Store («$9.99», «9,99 €»),
    /// а под числом остаётся только период (решение 02.01).
    private var symbolBesideNumber: Bool { AppLocale.language != "ru" }

    /// Знак валюты перед числом, если так его пишет App Store.
    private func symbolLeads(_ p: ProPlan) -> Bool {
        product(p)?.displayPrice.first.map { !$0.isNumber } ?? false
    }

    private func unit(_ p: ProPlan) -> String {
        if symbolBesideNumber { return p.periodWord }
        let symbol = symbol(p)
        return p.periodWord.hasPrefix("/") ? symbol + p.periodWord : "\(symbol) \(p.periodWord)"
    }

    /// Бесплатный пробный период годового плана, если он есть и ещё доступен: «7 дней».
    private var trial: String? {
        guard store.yearlyTrialEligible, let offer = product(.year)?.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        return ProPriceText.period(offer.period)
    }

    /// Скидка года относительно двенадцати месяцев по настоящим ценам.
    private var discount: Int? {
        guard let month = product(.month), let year = product(.year),
              month.priceFormatStyle.currencyCode == year.priceFormatStyle.currencyCode else { return nil }
        return ProPricing.discountPercent(monthly: month.price, yearly: year.price)
    }

    /// Метка на плитке «Год»: настоящая скидка; пока цен нет, скидка из макета (приглушённая).
    private var discountTag: String? {
        if let discount { return "−" + AppLocale.percent(discount) }
        return isPlaceholder(.year) ? "−" + AppLocale.percent(38) : nil
    }

    private var note: String {
        guard let product = product(plan) else {
            return isLoading ? L("Загружаем цены") : L("Покупка скоро появится")
        }
        switch plan {
        case .month:
            return L("Отмена в любой момент")
        case .year:
            let perMonth = ProPriceText.money(ProPricing.monthlyEquivalent(yearly: product.price), like: product)
            if let trial { return L("\(trial) бесплатно, потом \(product.displayPrice) в год") }
            if let discount { return L("\(perMonth) в месяц, −\(discount)%") }
            return L("\(perMonth) в месяц")
        case .lifetime:
            return L("Один раз, без подписки")
        }
    }

    private var ownsSelected: Bool { access.plan == plan || access.plan == .lifetime }

    private var cta: String {
        if access.plan == .lifetime { return L("Pro уже с вами навсегда") }
        if access.plan == plan { return L("Это ваш текущий план") }
        guard let product = product(plan) else { return plan == .lifetime ? L("Купить навсегда") : L("Оформить") }
        switch plan {
        case .month: return L("Оформить за \(product.displayPrice) в месяц")
        case .year:
            if let trial { return L("Попробовать \(trial) бесплатно") }
            return L("Оформить за \(product.displayPrice) в год")
        case .lifetime: return L("Купить навсегда за \(product.displayPrice)")
        }
    }

    /// Обязательное пояснение под кнопкой: автопродление и где отменить; для «Навсегда» разовая покупка.
    private var disclosure: String {
        // Цельные фразы: в других языках порядок слов свой, из кусочков их не собрать.
        let price = product(plan)?.displayPrice
        switch plan {
        case .month:
            if let price {
                return L("Подписка продлевается автоматически каждый месяц за \(price), пока вы её не отмените. Отменить можно в настройках Apple ID.")
            }
            return L("Подписка продлевается автоматически каждый месяц, пока вы её не отмените. Отменить можно в настройках Apple ID.")
        case .year:
            switch (trial, price) {
            case let (trial?, price?):
                return L("Первые \(trial) бесплатно. Потом подписка продлевается автоматически каждый год за \(price), пока вы её не отмените. Отменить можно в настройках Apple ID.")
            case let (trial?, nil):
                return L("Первые \(trial) бесплатно. Потом подписка продлевается автоматически каждый год, пока вы её не отмените. Отменить можно в настройках Apple ID.")
            case let (nil, price?):
                return L("Подписка продлевается автоматически каждый год за \(price), пока вы её не отмените. Отменить можно в настройках Apple ID.")
            default:
                return L("Подписка продлевается автоматически каждый год, пока вы её не отмените. Отменить можно в настройках Apple ID.")
            }
        case .lifetime:
            let extra = access.plan?.isSubscription == true
                ? L(" Текущую подписку нужно отменить отдельно в настройках Apple ID.") : ""
            return L("Разовая покупка без подписки и автопродления. Pro остаётся с вами навсегда.") + extra
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            BloomBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Spacer()
                        RoundIconButton(systemName: "xmark", label: L("Закрыть")) { dismiss() }
                    }
                    .padding(.top, 4)

                    BloomTitle(title: "Douceur Pro",
                               subtitle: L("Всё главное бесплатно. Pro для тех, кто ведёт коллекцию всерьёз."))
                        .padding(.top, 6)

                    ShaderTile(shader: .lilac, radius: 28, padding: 16) {
                        HStack(spacing: 14) {
                            MoodOrb(emotion: .wink, size: 58)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(L("Спун")).font(.app(size: 13, weight: .semibold)).foregroundStyle(Color(light: 0x4B3F7A, dark: 0xE4DCFF))
                                Text(L("С Pro я сам напомню тебе о сроках. Ничего не пропадёт."))
                                    .font(.app(size: 15, weight: .medium))
                                    .foregroundStyle(Color.bloomInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.top, 18)

                    Text(L("План")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.top, 24)
                    // Решение r14: плитки цен из варианта B — «Год» выше остальных, на ауре, с меткой скидки.
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(ProPlan.allCases, id: \.self) { planTile($0) }
                    }
                    .padding(.top, 20)
                    Text(note)
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                        .contentTransition(.opacity)
                        .accessibilityIdentifier("pro-plan-note")

                    Text(L("Что даёт Pro")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .padding(.top, 26)
                    VStack(spacing: 0) {
                        ForEach(Array(ProFeature.all.enumerated()), id: \.element.id) { i, f in
                            if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 52) }
                            HStack(spacing: 12) {
                                FeatureIcon(feature: f, size: 40)
                                    .opacity(f.soon ? 0.55 : 1)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(f.title).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                    Text(f.text).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                                if f.soon { SoonTag() }
                            }
                            .padding(.vertical, 10)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(f.soon ? L("\(f.title), скоро. \(f.text)") : "\(f.title). \(f.text)")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .bloomCardShadow()
                    .padding(.top, 10)

                    Text(L("Если Pro закончится, ничего не удалится: всё добавленное останется с вами."))
                        .font(.app(size: 12))
                        .foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 14).padding(.horizontal, 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 250)
            }
            .scrollIndicators(.hidden)
            // Только для снимков: `-pro-scroll` — экран прокручен вниз.
            .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("-pro-scroll") ? .bottom : .top)
            ProPurchaseBar(title: cta,
                           isWorking: store.purchasing != nil || (isLoading && !ownsSelected),
                           isEnabled: !ownsSelected && product(plan) != nil,
                           notice: notice,
                           disclosure: disclosure,
                           isRestoring: store.isRestoring,
                           buy: buy,
                           restore: restore)
        }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        .task { await store.loadProducts() }
    }

    private func planTile(_ p: ProPlan) -> some View {
        let on = plan == p
        let dim = isPlaceholder(p)
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Button {
            Haptics.selection()
            withAnimation(.snappy) { plan = p }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Плитка «Год» светлая в обеих темах: текст на ней всегда тёмный.
                Text(p.title).font(.app(size: ProPlan.titleSize, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(p == .year ? Color(hex: 0x17161C) : Color.bloomInk)
                Spacer(minLength: 10)
                Group {
                    HStack(alignment: .bottom, spacing: 4) {
                        let mark = Text(symbol(p)).font(.app(size: 15, weight: .semibold))
                            .foregroundStyle(p == .year ? Color(hex: 0x17161C) : Color.bloomInk).padding(.bottom, -2)
                        if symbolBesideNumber, symbolLeads(p) { mark }
                        DotNumber(text: digits(p), size: digitSize(digits(p)), color: p == .year ? Color(hex: 0x17161C) : .bloomInk)
                        if symbolBesideNumber, !symbolLeads(p) { mark }
                    }
                    Text(unit(p)).font(.app(size: 12)).foregroundStyle(p == .year ? Color(hex: 0x4A4656) : Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.top, 5)
                }
                .opacity(dim ? 0.85 : 1)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: p == .year ? 136 : 118)
            .background {
                if p != .year {
                    shape.fill(Color.bloomCard)
                } else {
                    // 30.12: снова переливающаяся лавандовая аура, днём и ночью.
                    AuraBackground(style: .lilac).clipShape(shape)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(on ? Color.bloomInk : Color.white.opacity(0.8), lineWidth: on ? 1.5 : 1))
            .overlay(alignment: .top) {
                if p == .year, let discountTag {
                    AccentTag(text: discountTag).offset(y: -10)
                }
            }
            .bloomCardShadow()
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tileLabel(p))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Длинные суммы (другая валюта, копейки) рисуем мельче, чтобы число не вылезало из плитки.
    private func digitSize(_ text: String) -> CGFloat {
        switch text.count {
        case ...5: 21
        case 6: 17
        case 7: 15
        default: 12
        }
    }

    private func tileLabel(_ p: ProPlan) -> String {
        guard let product = product(p) else { return L("\(p.title), цена пока недоступна") }
        return "\(p.title), \(product.displayPrice) \(p.periodWord)"
    }

    // MARK: Действия

    private func show(_ text: String) {
        noticeID += 1
        let id = noticeID
        withAnimation(.snappy) { notice = text }
        Task {
            try? await Task.sleep(for: .seconds(5))
            if noticeID == id { withAnimation(.snappy) { notice = nil } }
        }
    }

    private func buy() {
        let chosen = plan
        Task {
            switch await store.purchase(chosen) {
            case .success:
                Haptics.success()
                dismiss()
                UndoCenter.shared.inform(L("Douceur Pro подключён"))
            case .cancelled:
                break
            case .pending:
                show(L("Покупка ждёт подтверждения. Pro включится, как только её одобрят"))
            case .failed:
                show(L("Не получилось оформить покупку. Попробуйте ещё раз"))
            }
        }
    }

    private func restore() {
        Task {
            switch await store.restore() {
            case .restored:
                Haptics.success()
                dismiss()
                UndoCenter.shared.inform(L("Покупки восстановлены"))
            case .nothingFound:
                show(L("Покупок не найдено"))
            case .cancelled:
                break
            case .failed:
                show(L("Не получилось восстановить покупки. Попробуйте позже"))
            }
        }
    }
}
