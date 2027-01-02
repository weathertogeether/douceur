import SwiftUI
import SwiftData

/// Статистика, вариант C (холст дизайнера): «Месяц / Год», траты по валютам, «До дна», «Истёк срок»,
/// серия дней, любимые бренды и «Чаще всего». Мало данных — Спун.
/// Pro: «Год» и «Чаще всего»; в бесплатной версии на их месте — мягкая заглушка с переходом на экран Pro.
struct StatsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Query private var products: [Product]
    @State private var period: StatsSummary.Period = {
        ProcessInfo.processInfo.arguments.contains("-stats-year") ? .year : .month
    }()

    @State private var showsPro = false
    @State private var list: StatsList?

    private var stats: StatsSummary { StatsSummary(products: products, period: period) }
    /// «Год» — Pro; без Pro показываем заглушку вместо цифр года.
    private var yearLocked: Bool { period == .year && !ProAccess.isPro }

    private static let ru = AppLocale.current

    var body: some View {
        let s = stats
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismiss() }
                    Spacer(minLength: 0)
                    BloomSegmented(options: StatsSummary.Period.allCases.map { ($0, $0.title) }, selection: $period,
                                   locked: ProAccess.isPro ? [] : [.year])
                        .frame(width: 200)
                }
                .padding(.top, 4)

                BloomTitle(title: L("Статистика"), subtitle: periodTitle(s.interval.start))
                    .padding(.top, 14)

                if yearLocked {
                    proTeaser(title: L("Итоги года (Pro)"),
                              text: L("Сколько потрачено за год, сколько баночек до дна и что вы используете чаще всего."))
                        .padding(.top, 20)
                } else if s.isSparse {
                    sparse.padding(.top, 20)
                } else {
                    spendTile(s.spend).padding(.top, 20)
                    HStack(spacing: 12) {
                        Button { list = .finished } label: { finishedTile(s) }
                            .buttonStyle(.plain)
                            .accessibilityHint(L("Открыть список"))
                        Button { list = .expired } label: { expiredTile(s) }
                            .buttonStyle(.plain)
                            .accessibilityHint(L("Открыть список"))
                            .frame(width: 128)
                    }
                    .frame(height: 164)
                    .padding(.top, 12)
                    streakCard(s).padding(.top, 12)
                    if !s.topBrands.isEmpty { brandsCard(s).padding(.top, 12) }
                    if !s.mostUsed.isEmpty {
                        if ProAccess.isPro {
                            mostUsedCard(s).padding(.top, 12)
                        } else {
                            proTeaser(title: L("Чаще всего (Pro)"),
                                      text: L("Три средства, которые вы отмечаете чаще остальных."))
                                .padding(.top, 12)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BloomInsets.tabBar)
        }
        // Только для снимков: `-stats-bottom` — низ экрана (бренды, «Чаще всего»).
        .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("-stats-bottom") ? .bottom : .top)
        .scrollIndicators(.hidden)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showsPro) { ProInfoView() }
        // Только для снимков: `-stats-open-finished` — сразу список «До дна».
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-stats-open-finished") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { list = .finished }
            }
        }
        .navigationDestination(item: $list) { kind in
            StatsProductList(title: kind == .finished ? L("До дна") : L("Выброшено"),
                             subtitle: periodTitle(stats.interval.start),
                             products: kind == .finished ? stats.finishedProducts : stats.expiredProducts,
                             empty: kind == .finished ? L("За этот период ничего не закончилось")
                                                      : L("За этот период ничего не выброшено"))
        }
    }

    // MARK: - Pro

    private func proTeaser(title: String, text: String) -> some View {
        Button { showsPro = true } label: {
            ShaderTile(shader: .lilac, radius: 24, padding: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.fill").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                        Text(title).font(.app(size: 17, weight: .semibold))
                    }
                    .foregroundStyle(Color.bloomInk)
                    Text(text).font(.app(size: 13)).foregroundStyle(Color.bloomAuraText)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text(L("Подробнее о Pro")).font(.app(size: 15, weight: .semibold))
                        Image(systemName: "arrow.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Color.bloomOnAction)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(Color.bloomAction, in: Capsule())
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(L("Открыть экран Pro"))
    }

    // MARK: - Форматирование

    private func periodTitle(_ start: Date) -> String {
        let f = DateFormatter(); f.locale = Self.ru
        f.dateFormat = period == .month ? "LLLL" : "yyyy"
        let s = f.string(from: start)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private func amount(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...0)).grouping(.automatic).locale(Self.ru))
    }

    private func money(_ value: Double, _ code: String) -> String {
        "\(amount(value)) \(Lifecycle.symbol(for: code))"
    }

    // MARK: - Траты

    private func spendTile(_ spend: StatsSummary.Spend) -> some View {
        ShaderTile(shader: .warm, radius: 30, padding: 20, neon: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(period == .month ? L("Потрачено за месяц") : L("Потрачено за год"))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                    Spacer(minLength: 8)
                    if !spend.otherCurrencies.isEmpty {
                        Text(L("по валютам")).font(.app(size: 13)).foregroundStyle(Color.bloomAuraText)
                    }
                }
                if spend.isEmpty {
                    Text(L("Цен пока нет"))
                        .font(.app(size: 17, weight: .semibold)).padding(.top, 18)
                    Text(L("Добавьте цену в разделе «Покупка» карточки, и траты появятся здесь."))
                        .font(.app(size: 13)).foregroundStyle(Color.bloomAuraText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                } else {
                    HStack(alignment: .bottom, spacing: 8) {
                        DotNumber(text: amount(spend.mainTotal), size: spend.mainTotal >= 100_000 ? 40 : 54)
                        Text(Lifecycle.symbol(for: spend.mainCurrency))
                            .font(.app(size: 22, weight: .semibold))
                            .padding(.bottom, -2)
                    }
                    .padding(.top, 16)
                    if spend.mainTotal > 0 {
                        splitBar(spend).padding(.top, 20)
                        HStack {
                            // Пустую часть не показываем: «Уход · 0 ₽» только путает.
                            if spend.care > 0 { legend(scheme == .dark ? (DarkTheme.graphite ? .bloomAqua : Color(hex: 0xFF6FA0)) : .bloomAquaDeep, L("Уход · \(money(spend.care, spend.mainCurrency))")) }
                            Spacer(minLength: 8)
                            if spend.makeup > 0 { legend(makeupColors[0], L("Косметичка · \(money(spend.makeup, spend.mainCurrency))")) }
                        }
                        .padding(.top, 10)
                    }
                    if !spend.otherCurrencies.isEmpty {
                        // Курсов в приложении нет — другие валюты отдельно, без пересчёта.
                        Text(L("Ещё \(spend.otherCurrencies.map { money($0.total, $0.code) }.joined(separator: ", ")), без пересчёта"))
                            .font(.app(size: 13)).foregroundStyle(Color.bloomAuraText)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 8)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Цвета графиков. Днём палитра 27.12 (аква — уход, лаванда — косметичка), ночью прежние.
    /// Тема берётся у экрана: внутри пастельной плитки тёмной темы окружение принудительно светлое.
    private var careColors: [Color] {
        scheme == .dark && !DarkTheme.graphite ? [Color(hex: 0xFF8FB0), Color(hex: 0xFF6A4D)] : (scheme == .dark ? [Color(hex: 0xBFEBEB), .bloomAqua] : [.bloomAqua, .bloomAquaDeep])
    }
    private var makeupColors: [Color] {
        scheme == .dark && !DarkTheme.graphite ? [Color(hex: 0x6EE0BE), Color(hex: 0xB8F06A)] : [Color(hex: 0xA996F2), .bloomLavender]
    }

    private func splitBar(_ spend: StatsSummary.Spend) -> some View {
        GeometryReader { geo in
            let total = max(spend.care + spend.makeup + spend.other, 1)
            HStack(spacing: 2) {
                Capsule().fill(LinearGradient(colors: careColors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(geo.size.width * spend.care / total - 1, spend.care > 0 ? 6 : 0))
                Capsule().fill(LinearGradient(colors: makeupColors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(geo.size.width * spend.makeup / total - 1, spend.makeup > 0 ? 6 : 0))
                if spend.other > 0 { Capsule().fill(Color.white.opacity(0.7)) }
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 10, height: 10).overlay(Circle().stroke(Color.bloomCard, lineWidth: 1.5))
            Text(text).font(.app(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    // MARK: - До дна / Истёк срок

    private func finishedTile(_ s: StatsSummary) -> some View {
        ShaderTile(shader: .cool, radius: 30, padding: 18) {
            VStack(alignment: .leading, spacing: 0) {
                Text(L("До дна")).font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                Spacer(minLength: 8)
                HStack(alignment: .bottom, spacing: 8) {
                    DotNumber(text: "\(s.finished)", size: 44)
                    Text(BloomFormat.plural(s.finished, "закончилось|закончились|закончились"))
                        .font(.app(size: 15, weight: .medium)).padding(.bottom, -2)
                }
                Text(comparison(s))
                    .font(.app(size: 13)).foregroundStyle(Color.bloomAuraText)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func comparison(_ s: StatsSummary) -> String {
        // Цельные фразы на каждый случай: так их можно перевести.
        let month = period == .month
        let diff = s.finished - s.finishedPrevious
        if diff == 0 {
            if s.finished == 0 { return L("Пока ни одной пустой баночки") }
            return month ? L("Столько же, сколько в прошлом месяце") : L("Столько же, сколько в прошлом году")
        }
        let n = abs(diff)
        switch (n == 1, diff > 0, month) {
        case (true, true, true): return L("на одно больше, чем в прошлом месяце")
        case (true, true, false): return L("на одно больше, чем в прошлом году")
        case (true, false, true): return L("на одно меньше, чем в прошлом месяце")
        case (true, false, false): return L("на одно меньше, чем в прошлом году")
        case (false, true, true): return L("на \(n) больше, чем в прошлом месяце")
        case (false, true, false): return L("на \(n) больше, чем в прошлом году")
        case (false, false, true): return L("на \(n) меньше, чем в прошлом месяце")
        case (false, false, false): return L("на \(n) меньше, чем в прошлом году")
        }
    }

    private func expiredTile(_ s: StatsSummary) -> some View {
        ShaderTile(shader: .lilac, radius: 30, padding: 18) {
            VStack(alignment: .leading, spacing: 0) {
                // Приёмка 21, R12-2: всё выброшенное за период (и до срока, и просрочка).
                Text(L("Выброшено")).font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                Spacer(minLength: 8)
                DotNumber(text: "\(s.expired)", size: 44)
                Text(BloomFormat.plural(s.expired, "средство|средства|средств"))
                    .font(.app(size: 15, weight: .medium)).padding(.top, 8)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("Выброшено: \(BloomFormat.products(s.expired))"))
    }

    // MARK: - Дней подряд

    private func streakCard(_ s: StatsSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // Решение r15: не «N дней подряд» (пропуск обнулял), а «N из 7 дней с уходом» с кольцом.
            HStack(spacing: 16) {
                CareRing(value: s.daysWithCareLastWeek, total: 7)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("\(s.daysWithCareLastWeek) из 7 дней")).font(.app(size: 22, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                    Text(L("с уходом за последние 7 дней")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    Text(careLine(s.daysWithCareLastWeek)).font(.app(size: 13)).foregroundStyle(Color.bloomInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .accessibilityElement(children: .combine)
            let days = AppLocale.weekdaysShort(ru: ["пн", "вт", "ср", "чт", "пт", "сб", "вс"])
            VStack(spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(days, id: \.self) { d in
                        Text(d).font(.app(size: 12, weight: .medium)).foregroundStyle(Color.bloomMuted)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { col in
                            let i = row * 7 + col
                            dayDot(s.twoWeeks[i], isToday: i == lastPastIndex(s))
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .padding(.top, 12)
            .accessibilityHidden(true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private func careLine(_ n: Int) -> String {
        switch n {
        case 7: L("Каждый день, так держать")
        case 4...6: L("Почти каждый день")
        case 1...3: L("Хорошее начало")
        default: L("Отмечайте средства, и кольцо заполнится")
        }
    }

    private func lastPastIndex(_ s: StatsSummary) -> Int {
        s.twoWeeks.lastIndex { $0 != nil } ?? 13
    }

    @ViewBuilder private func dayDot(_ used: Bool?, isToday: Bool) -> some View {
        let size: CGFloat = 26
        switch used {
        case .some(true):
            Circle().fill(Color.bloomAccent).frame(width: size, height: size)
                .overlay(Circle().stroke(Color.bloomInk, lineWidth: isToday ? 2 : 0))
        case .some(false):
            Circle().strokeBorder(Color.bloomInk.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                .frame(width: size, height: size)
                .overlay(Circle().stroke(Color.bloomInk, lineWidth: isToday ? 2 : 0))
        case .none:
            Circle().fill(Color.bloomCanvas).frame(width: size, height: size)
        }
    }

    // MARK: - Бренды и «Чаще всего»

    private func brandsCard(_ s: StatsSummary) -> some View {
        let maxCount = max(s.topBrands.first?.count ?? 1, 1)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("Любимые бренды")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                Text(L("по числу средств")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
            }
            ForEach(Array(s.topBrands.enumerated()), id: \.offset) { i, brand in
                HStack(spacing: 12) {
                    Text(brand.name).font(.app(size: 15, weight: .medium)).foregroundStyle(Color.bloomInk)
                        .lineLimit(1).frame(width: 110, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.bloomLine)
                            Capsule().fill(LinearGradient(colors: i < 2 ? careColors : makeupColors,
                                                          startPoint: .leading, endPoint: .trailing))
                                .frame(width: geo.size.width * CGFloat(brand.count) / CGFloat(maxCount))
                        }
                    }
                    .frame(height: 8)
                    Text("\(brand.count)").font(.app(size: 15)).foregroundStyle(Color.bloomMuted).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    private func mostUsedCard(_ s: StatsSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("Чаще всего")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 8)
                Text(L("по отметкам")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            ForEach(Array(s.mostUsed.enumerated()), id: \.element.id) { i, item in
                if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                NavigationLink { ProductDetailView(product: item.product) } label: {
                    HStack(spacing: 12) {
                        ProductThumb(product: item.product, size: CGSize(width: 44, height: 44), radius: 14)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.product.displayName).font(.app(size: 15, weight: .semibold))
                                .foregroundStyle(Color.bloomInk).lineLimit(1)
                            if !item.product.brand.isEmpty {
                                Text(item.product.brand).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(1)
                            }
                        }
                        Spacer(minLength: 8)
                        (Text("\(item.count) ").font(.app(size: 17, weight: .semibold)).foregroundColor(Color.bloomInk)
                         + Text(BloomFormat.plural(item.count, "раз|раза|раз")).font(.app(size: 13)).foregroundColor(Color.bloomMuted))
                    }
                    .frame(minHeight: 64)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }

    // MARK: - Мало данных

    private var sparse: some View {
        VStack(spacing: 14) {
            MoodOrb(mood: .current(), size: 72)
            Text(L("Пока считать почти нечего"))
                .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
            Text(L("Отмечай средства, добавляй цены, и я соберу тут твою статистику."))
                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(L("Спун")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .bloomCardShadow()
    }
}

enum StatsList: Hashable { case finished, expired }

/// Список по нажатию на плитку статистики: закончившиеся или просроченные за период.
struct StatsProductList: View {
    let title: String
    let subtitle: String
    let products: [Product]
    let empty: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismiss() }
                    Spacer()
                }
                .padding(.top, 4)
                BloomTitle(title: title, subtitle: subtitle).padding(.top, 14)
                if products.isEmpty {
                    Text(empty).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).padding(.top, 20)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(products.enumerated()), id: \.element.id) { i, product in
                            if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                            NavigationLink { ProductDetailView(product: product) } label: {
                                BloomProductLine(product: product)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 18)
                    .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .bloomCardShadow()
                    .padding(.top, 20)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BloomInsets.tabBar)
        }
        .scrollIndicators(.hidden)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}

/// Кольцо прогресса «дни с уходом»: мятная дуга (ночью лаймовая) на светлой дорожке.
struct CareRing: View {
    let value: Int
    let total: Int
    var size: CGFloat = 72

    var body: some View {
        ZStack {
            Circle().stroke(Color.bloomLine, lineWidth: 9)
            Circle()
                .trim(from: 0, to: CGFloat(min(value, total)) / CGFloat(max(total, 1)))
                .stroke(Color.bloomAccent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(value)").font(.app(size: 20, weight: .semibold)).foregroundStyle(Color.bloomInk)
        }
        .frame(width: size, height: size)
        .animation(.snappy, value: value)
        .accessibilityHidden(true)
    }
}


/// Вход в статистику с главной: белая плашка с нейтральной иконкой и итогом месяца.
struct StatsEntryRow: View {
    @Query private var products: [Product]

    var body: some View {
        // Подписка на смену дня: «уход N из 7» считается от сегодня (R19-1).
        let _ = DayClock.shared.today
        let s = StatsSummary(products: products, period: .month)
        NavigationLink { StatsView() } label: {
            HStack(spacing: 12) {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(BloomTint.neutral.ink)
                    .frame(width: 36, height: 36)
                    .background(BloomTint.neutral.soft, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("Статистика")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text(subtitle(s)).font(.app(size: 13)).foregroundStyle(Color.bloomMuted).lineLimit(2).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomChevron).accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .bloomCardShadow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Статистика"))
        .accessibilityValue(subtitle(s))
    }

    private func subtitle(_ s: StatsSummary) -> String {
        let f = AppLocale.dateFormatter(ru: "LLLL", template: "LLLL")
        let month = f.string(from: s.interval.start)
        return L("\(month.prefix(1).uppercased() + month.dropFirst()) · до дна \(s.finished) · уход \(s.daysWithCareLastWeek) из 7")
    }
}
