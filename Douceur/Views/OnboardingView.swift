import SwiftUI
import SwiftData

/// Шесть коротких экранов при первом запуске. Показываются один раз; можно пропустить.
/// На каждом экране белая карточка с живым кусочком интерфейса, а цвет даёт фон: у страницы свой
/// оттенок палитры сверху, к 60% высоты он уходит в обычный фон приложения.
struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = 0
    /// «Посмотреть Pro»: экран Pro открывается поверх, после его закрытия ознакомление завершается.
    @State private var showsPro = false
    /// Шрифт крупнее обычного: карточка с примером ниже, текст не доходит до точек страниц (R15-9).
    @Environment(\.dynamicTypeSize) private var typeSize
    private var isLargeType: Bool { typeSize > .large }

    private struct Page {
        let title: String
        let text: String
        /// Цвета фона сверху вниз; последний уходит в фон приложения.
        let tints: [UInt32]
    }

    private let pages: [Page] = [
        Page(title: L("Вся косметика на одной полке"),
             text: L("Уход и косметичка рядом, с фото и сроками. Не хватает категории? В конце ряда есть «+\u{00A0}Новое»: с Pro можно создать свою."),
             tints: [0xBFE6E7]),
        Page(title: L("Знакомьтесь, это Спун"),
             text: L("Имя у него от слова «спать»: он тот ещё соня. Зато днём бодрый: присматривает за полкой и волнуется, когда срок близко."),
             tints: [0xDCD0FF]),
        Page(title: L("Вы добавляете, Douceur считает"),
             text: L("Хватит названия: бренд и тип приложение подскажет. А ещё посчитает сроки, траты и то, что использовано до дна."),
             tints: [0xC6EFDD]),
        Page(title: L("Фото без фотосессии"),
             text: L("Нажмите на камеру у фото и выберите «Найти в интернете». Название уже вписано, останется выбрать подходящий снимок."),
             tints: [0xBFE6E7, 0xDCD0FF]),
        Page(title: L("Подборки на любой случай"),
             text: L("Зажмите карточку на полке, отметьте остальные и нажмите «В подборку». «Поездка» уже ждёт, а свои подборки открывает Pro."),
             tints: [0xF5EBC8]),
        Page(title: "Douceur Pro",
             text: L("Бесплатно – до пяти средств каждого типа и подборка «Поездка». Pro снимает лимит и добавляет напоминания о сроках, свои категории и подборки, статистику за год."),
             tints: [0xDCD0FF, 0xBFE6E7])
    ]

    private var isLast: Bool { page == pages.count - 1 }

    /// Высота карточки с примером: одна на всех экранах; на маленьких телефонах меньше.
    /// При крупном шрифте тоже ниже: место нужно тексту.
    private static func exampleHeight(screen: CGFloat, largeType: Bool) -> CGFloat {
        let share: CGFloat = largeType ? 0.32 : 0.38
        let wanted: CGFloat = (screen * share).rounded()
        return min(OnboardingMetrics.maxHeight, max(CGFloat(200), wanted))
    }

    var body: some View {
        GeometryReader { geo in
            let exampleHeight: CGFloat = Self.exampleHeight(screen: geo.size.height, largeType: isLargeType)
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L("Пропустить")) { finish() }
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                        .frame(minHeight: 44)
                        .opacity(isLast ? 0 : 1)
                        .disabled(isLast)
                        .accessibilityHidden(isLast)
                }
                .padding(.horizontal, 24)

                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { index in
                        VStack(spacing: 0) {
                            OnboardingExampleCard(height: exampleHeight) { example(index) }
                                .padding(.horizontal, 24)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 12) {
                                Text(pages[index].title)
                                    .font(.app(size: 32, weight: .medium))
                                    .foregroundStyle(Color.bloomInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityAddTraits(.isHeader)
                                Text(pages[index].text)
                                    .font(.app(size: 16))
                                    .foregroundStyle(Color.bloomMuted)
                                    .lineSpacing(2)
                                    .minimumScaleFactor(isLargeType ? 0.65 : 0.8)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 28)
                            .padding(.top, 26)
                            Spacer(minLength: 0)
                        }
                        .padding(.top, 4)
                        .padding(.bottom, isLargeType ? 16 : 0)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 6) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? Color.bloomInk : Color.bloomInk.opacity(0.15))
                            .frame(width: index == page ? 22 : 7, height: 7)
                    }
                }
                .padding(.bottom, 22)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
                .accessibilityHidden(true)

                Button {
                    if !isLast {
                        Haptics.soft()
                        withAnimation { page += 1 }
                    } else {
                        finish()
                    }
                } label: {
                    Text(isLast ? L("Начать") : L("Дальше"))
                }
                .buttonStyle(BloomPrimaryButtonStyle())
                .padding(.horizontal, 24)

                if isLast {
                    Button {
                        Haptics.soft()
                        // Ознакомление считается пройденным уже сейчас: экран Pro открыт поверх него.
                        UserDefaults.standard.set(true, forKey: "onboarding-seen")
                        showsPro = true
                    } label: {
                        Text(L("Посмотреть Pro"))
                            .font(.app(size: 15, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                    .padding(.top, 4)
                    .accessibilityIdentifier("onboarding-pro")
                }
            }
            .padding(.bottom, 12)
            .animation(.snappy, value: isLast)
        }
        .background { background }
        .sheet(isPresented: $showsPro, onDismiss: { onFinish() }) { ProInfoView() }
        .onAppear {
            // Только для проверки в симуляторе: `-onboarding-page 0…5`.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-onboarding-page"), i + 1 < args.count, let p = Int(args[i + 1]) {
                page = min(max(p, 0), pages.count - 1)
            }
        }
    }

    /// Фон: обычный фон приложения, поверх цвет страницы сверху вниз. Слои меняются плавно при перелистывании.
    private var background: some View {
        ZStack {
            BloomBackground()
            ForEach(pages.indices, id: \.self) { index in
                LinearGradient(stops: tintStops(pages[index].tints), startPoint: .top, endPoint: .bottom)
                    .opacity(index == page ? 1 : 0)
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.45), value: page)
        .accessibilityHidden(true)
    }

    private func tintStops(_ tints: [UInt32]) -> [Gradient.Stop] {
        let strength: Double = 1
        let fadeEnd: CGFloat = 0.6
        guard let first = tints.first, let last = tints.last else { return [] }
        var stops: [Gradient.Stop] = [Gradient.Stop(color: Color(hex: first).opacity(strength), location: 0)]
        if tints.count > 1 {
            // Два цвета: второй появляется на полпути и уже слабее, дальше оба уходят в фон.
            let middle: CGFloat = fadeEnd * 0.5
            stops.append(Gradient.Stop(color: Color(hex: last).opacity(strength * 0.7), location: middle))
        }
        stops.append(Gradient.Stop(color: Color(hex: last).opacity(0), location: fadeEnd))
        return stops
    }

    @ViewBuilder private func example(_ index: Int) -> some View {
        switch index {
        case 0: OnboardingShelfExample()
        case 1: OnboardingSpoonExample()
        case 2: OnboardingAddExample()
        case 3: OnboardingPhotoExample()
        case 4: OnboardingCollectionExample()
        default: OnboardingProExample()
        }
    }

    private func finish() {
        Haptics.success()
        UserDefaults.standard.set(true, forKey: "onboarding-seen")
        onFinish()
    }
}

// MARK: - Карточка с примером

private enum OnboardingMetrics {
    /// Высота, под которую свёрстаны примеры.
    static let designHeight: CGFloat = 280
    /// Пример показывается крупнее, чем свёрстан: до 320 pt высоты (масштаб до 1,14).
    static let maxHeight: CGFloat = 320
}

/// Белая карточка одной высоты на всех экранах. Пример свёрстан под `OnboardingMetrics.designHeight`;
/// если карточка ниже (маленький телефон), он целиком уменьшается.
private struct OnboardingExampleCard<Content: View>: View {
    let height: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        GeometryReader { geo in
            let scale: CGFloat = height / OnboardingMetrics.designHeight
            let width: CGFloat = geo.size.width
            content
                .frame(width: width / scale, height: OnboardingMetrics.designHeight)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: width, height: height, alignment: .topLeading)
        }
        .frame(height: height)
        .background(Color.bloomCard)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.bloomCardLine, lineWidth: 1))
        .shadow(color: Color.bloomShadow.opacity(0.07), radius: 14, y: 6)
    }
}

// MARK: - Примеры

/// Полка: четыре настоящие плитки средств 2×2. Средства не записаны в базу, живут только здесь.
private struct OnboardingShelfExample: View {
    /// Создаются один раз за запуск: в «фото» рисуется флакон, это не мгновенно.
    private static let products: [Product] = {
        func make(_ name: String, _ brand: String, _ category: ProductCategory, state: ProductState = .open,
                  favorite: Bool = false, remaining: Int = 100) -> Product {
            let product = Product(name: name, brand: brand)
            product.category = category
            product.hasCategory = true
            product.changeState(to: state)
            product.isFavorite = favorite
            product.remainingPercent = remaining
            return product
        }
        let cleanser = make("Gentle Cleanser", "CeraVe", .cleanser)
        let travel = make(L("Дорожный тонер"), "celimax", .toner)
        let toner = make("Noni Toner", "celimax", .toner, state: .closed, favorite: true)
        toner.photoData = DemoData.demoBottle(body: (0.30, 0.62, 0.42), cap: (0.95, 0.95, 0.93))
        let ampoule = make("Noni Energy Ampoule", "celimax", .serum, favorite: true, remaining: 65)
        ampoule.photoData = DemoData.demoBottle(body: (0.93, 0.55, 0.16), cap: (0.20, 0.16, 0.12))
        return [cleanser, travel, toner, ampoule]
    }()

    /// Плитки настоящего размера, уменьшенные целиком; верхний ряд уходит под край карточки.
    private static let scale: CGFloat = 0.8

    /// Ряд категорий с «+ Новое» в конце, как на вкладках «Уход» и «Косметичка».
    private var categoryRow: some View {
        HStack(spacing: 7) {
            chip(L("Лицо"), isOn: true)
            chip(L("Волосы"))
            chip(L("Тело"))
            HStack(spacing: 4) {
                Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                Text(L("Новое##чип")).font(.app(size: 13, weight: .semibold))
            }
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .overlay(Capsule().strokeBorder(Color.bloomTabActive, style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
            .fixedSize()
            .layoutPriority(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private func chip(_ title: String, isOn: Bool = false) -> some View {
        Text(title).font(.app(size: 13, weight: .semibold))
            .lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(isOn ? Color.bloomOnAction : Color.bloomInk)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(isOn ? Color.bloomAction : Color.bloomPlate, in: Capsule())
    }

    var body: some View {
        let items = Self.products
        GeometryReader { geo in
            let inset: CGFloat = 12
            let gridWidth: CGFloat = (geo.size.width - inset * 2) / Self.scale
            VStack(spacing: 10) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 10) {
                        ForEach(0..<2, id: \.self) { column in
                            ProductTile(product: items[row * 2 + column])
                        }
                    }
                }
            }
            .frame(width: gridWidth)
            .fixedSize(horizontal: false, vertical: true)
            .scaleEffect(Self.scale, anchor: .bottom)
            .frame(width: geo.size.width, height: geo.size.height - inset, alignment: .bottom)
            .overlay(alignment: .top) { categoryRow.padding(.vertical, 12).background(Color.bloomCard) }
        }
    }
}

/// Спун: живой шар и облачко с первой фразой. С «Уменьшением движения» неподвижен (это решает сам `MoodOrb`).
private struct OnboardingSpoonExample: View {
    var body: some View {
        VStack(spacing: 22) {
            MoodOrb(mood: .day, size: 120, emotion: .joy)
            Text(L("Привет! Я Спун, буду рядом"))
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(SpoonBubbleFill(), in: Capsule())
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// «Вы добавляете»: поле названия и подсказанный тип. «Douceur считает»: срок как на главной и строка статистики.
private struct OnboardingAddExample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Поле названия с уже введённым текстом и курсором.
            HStack(spacing: 2) {
                Text("Snail 96 Mucin").font(.app(size: 16)).foregroundStyle(Color.bloomInk)
                Rectangle().fill(Color.bloomAquaDeep).frame(width: 1.5, height: 18)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(height: 42)
            .background(Color.bloomCanvas, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.bloomCardLine, lineWidth: 1))

            // Тип определился сам.
            HStack(spacing: 6) {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                Text(L("Сыворотка")).font(.app(size: 13, weight: .semibold))
            }
            .foregroundStyle(Color.bloomAccentText)
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(Color.bloomAccent, in: Capsule())
            .padding(.top, 8)

            expiry.padding(.top, 10)

            HStack(spacing: 10) {
                SoftIcon(systemName: "chart.bar", tint: .aqua, size: 26)
                Text(L("Статистика")).font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(Color.bloomCanvas, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.bloomCardLine, lineWidth: 1))
            .padding(.top, 8)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Мини-карточка «Ближайший срок», как на главной: текстура геля, крупная цифра дней, название, шкала.
    private var expiry: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L("Ближайший срок")).font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
                Spacer(minLength: 8)
                ExpiryChip(tone: .soon, text: L("Срочно")).scaleEffect(0.8, anchor: .trailing)
            }
            .frame(height: 20)
            HStack(alignment: .bottom, spacing: 8) {
                DotNumber(text: "5", size: 34)
                Text(BloomFormat.days(5)).font(.app(size: 14, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .padding(.bottom, -2)
                Spacer(minLength: 8)
                (Text("Snail 96 Mucin").font(.app(size: 13, weight: .semibold)).foregroundColor(Color.bloomInk)
                 + Text(" · COSRX").font(.app(size: 12)).foregroundColor(Color.bloomMuted))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.top, 6)
            Spacer(minLength: 6)
            TickRuler(mark: 1 - 5.0 / 30)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .frame(height: 116)
        .background {
            ExpiryGelBackground()
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.bloomCardLine, lineWidth: 1))
    }
}

/// Поиск фото: строка с названием и выдача, один снимок уже выбран. Снимки нарисованы, чужих фото здесь нет.
private struct OnboardingPhotoExample: View {
    private static let shots: [UIImage] = {
        let colors: [((Double, Double, Double), (Double, Double, Double))] = [
            ((0.62, 0.84, 0.86), (0.97, 0.97, 0.97)), ((0.79, 0.72, 0.96), (0.30, 0.25, 0.45)),
            ((0.96, 0.78, 0.72), (0.98, 0.96, 0.93)), ((0.30, 0.62, 0.42), (0.95, 0.95, 0.93)),
            ((0.95, 0.88, 0.66), (0.35, 0.28, 0.18)), ((0.55, 0.66, 0.92), (0.96, 0.96, 0.98))
        ]
        return colors.compactMap { DemoData.demoBottle(body: $0.0, cap: $0.1).flatMap(UIImage.init(data:)) }
    }()

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.bloomMuted)
                Text("celimax Noni Toner").font(.app(size: 15)).foregroundStyle(Color.bloomInk).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Color.bloomPlate, in: Capsule())
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { column in shot(row * 3 + column) }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private func shot(_ index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let isOn = index == 3
        if Self.shots.indices.contains(index) {
            Color.clear
                .overlay { Image(uiImage: Self.shots[index]).resizable().scaledToFill() }
                .clipShape(shape)
                .overlay(shape.strokeBorder(isOn ? Color.bloomTabActive : Color.bloomCardLine, lineWidth: isOn ? 2.5 : 1))
                .overlay(alignment: .topTrailing) {
                    if isOn {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 20))
                            .symbolRenderingMode(.palette).foregroundStyle(Color.white, Color.bloomTabActive)
                            .padding(6)
                    }
                }
        }
    }
}

/// Мини-экран подборки «Поездка» в раскладке В: обложка сверху, поверх неё лист со скруглением.
/// Обложка та же, что у настоящей «Поездки»: ночное небо.
private struct OnboardingCollectionExample: View {
    private static let coverHeight: CGFloat = 158
    private static let sheetOverlap: CGFloat = 24

    var body: some View {
        VStack(spacing: 0) {
            CollectionCoverImage(image: CollectionCover.find(CollectionCover.tripID).image)
                .frame(height: Self.coverHeight)
            VStack(alignment: .leading, spacing: 4) {
                Text(L("Поездка"))
                    .font(.display(size: 26))
                    .foregroundStyle(Color.bloomInk)
                Text(BloomFormat.products(4))
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
                // Верх двух плиток средств: остальное уходит под край карточки.
                HStack(spacing: 10) {
                    plate("drop")
                    plate("sparkles")
                }
                .padding(.top, 10)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.bloomCanvas,
                        in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
            .padding(.top, -Self.sheetOverlap)
        }
        // На низкой карточке срезается низ, а не кнопки на обложке.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func plate(_ icon: String) -> some View {
        Color.bloomPlate
            .frame(height: 90)
            .overlay(alignment: .top) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(Color.bloomPlateIcon)
                    .padding(.top, 16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.bloomCardLine, lineWidth: 1))
            .overlay(alignment: .topTrailing) { R24SelectMark(isOn: true).padding(8) }
    }
}

/// Pro: реплика Спуна и три плитки тарифов, как на экране Pro. Цены настоящие, из App Store;
/// пока он не ответил, плитки без цены. Скидка и пробный период берутся из StoreKit, когда он уже ответил.
private struct OnboardingProExample: View {
    private var store: ProStore { .shared }
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Скидка года относительно двенадцати месяцев по настоящим ценам; пока цен нет, просто «Выгодно».
    private var yearTag: String {
        if let month = store.products[.month], let year = store.products[.year],
           month.priceFormatStyle.currencyCode == year.priceFormatStyle.currencyCode,
           let percent = ProPricing.discountPercent(monthly: month.price, yearly: year.price) {
            return "−" + AppLocale.percent(percent)
        }
        return L("Выгодно")
    }

    /// Подпись годового тарифа: пробный период из App Store; пока он не ответил, неделя из текста экрана.
    private var yearCaption: String {
        guard let year = store.products[.year] else { return L("7 дней бесплатно") }
        if store.yearlyTrialEligible, let offer = year.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
            return L("\(ProPriceText.period(offer.period)) бесплатно")
        }
        return L("Выгоднее, чем по месяцам")
    }

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 10) {
                MoodOrb(mood: .day, size: 46, emotion: .wink)
                Text(L("С Pro я сам напомню тебе о сроках"))
                    .font(.app(size: 14, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(SpoonBubbleFill(), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Spacer(minLength: 0)
            }
            HStack(alignment: .bottom, spacing: 8) {
                tile(.month, caption: L("Отмена в любой момент"))
                tile(.year, caption: yearCaption)
                tile(.lifetime, caption: L("Один раз, без подписки"))
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await store.loadProducts() }
    }

    private func tile(_ plan: ProPlan, caption: String) -> some View {
        let year = plan == .year
        let largeType = typeSize > .large
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let price = store.products[plan]?.displayPrice
        // Плитка «Год» светлая в обеих темах: текст на ней всегда тёмный.
        return VStack(alignment: .leading, spacing: 0) {
            Text(plan.title).font(.app(size: ProPlan.titleSize - 1, weight: .semibold))
                .lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(year ? Color(hex: 0x17161C) : Color.bloomInk)
            // Настоящая цена из App Store, как на экране Pro; пока её нет, плитка ниже и без пустого места (решение 01.01).
            if let price {
                Text(price).font(.app(size: 16, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.55)
                    .foregroundStyle(year ? Color(hex: 0x17161C) : Color.bloomInk)
                    .padding(.top, 6)
            }
            Spacer(minLength: 6)
            Text(caption).font(.app(size: 11, weight: .medium))
                .foregroundStyle(year ? Color(hex: 0x4A4656) : Color.bloomMuted)
                .lineLimit(3)
                .minimumScaleFactor(largeType ? 0.6 : 0.8)
                // Высота плитки постоянная: при крупном шрифте подпись сжимается, а не выходит за край.
                .fixedSize(horizontal: false, vertical: !largeType)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: (year ? 122 : 106) - (price == nil ? 18 : 0))
        .background {
            if year {
                LinearGradient(colors: BloomShader.lilac.lightGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                Color.bloomCanvas
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(year ? Color.bloomInk : Color.bloomCardLine, lineWidth: year ? 1.5 : 1))
        .overlay(alignment: .top) {
            if year {
                Text(yearTag)
                    .font(.app(size: 11, weight: .bold))
                    .foregroundStyle(Color.bloomAccentText)
                    .padding(.horizontal, 8)
                    .frame(height: 20)
                    .background(Color.bloomAccent, in: Capsule())
                    .offset(y: -10)
            }
        }
    }
}

#Preview {
    OnboardingView(onFinish: {})
}
