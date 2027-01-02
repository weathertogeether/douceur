import SwiftUI

// Визуальный язык Douceur «Гибрид»: фон #F8FAFA (с 27.12), белые карточки с тонкой линией, одна аура-плитка
// (размытое многоцветное свечение кодом) с тёмным текстом, точечные цифры,
// штрих-шкала, чёрные кнопки, Playfair + Manrope. Палитра с 27.12: аква, мята, лаванда, светлое золото, чернила.
// Эталон — макеты TH (THHome / THShelf / THCard).

extension Color {
    // Тёмная тема: A «графит» / B «ночная лаванда» — см. DarkTheme.swift.
    static let bloomCanvas = Color(light: 0xF8FAFA, dark: DarkTheme.pick(0x141315, 0x161321))
    static let bloomCard = Color(light: 0xFFFFFF, dark: DarkTheme.pick(0x201F22, 0x231E33))
    static let bloomInk = Color(light: 0x16151C, dark: DarkTheme.pick(0xF3F2F1, 0xF4F0FA))
    static let bloomMuted = Color(light: 0x57545F, dark: DarkTheme.pick(0xA9A6AC, 0xB0A8C6))
    /// 27.12: тонкая линия вокруг белой карточки на почти белом фоне. В тёмной теме её нет.
    static let bloomCardLine = Color(light: Color(hex: 0xE6ECEC), dark: .clear)
    static let bloomLine = Color(light: 0xEFEEF2, dark: DarkTheme.pick(0x2E2D30, 0x342D47))
    /// Подпись на ауре (чуть теплее чёрного). Аура и в тёмной теме светлая — цвет тот же.
    /// Текст на цветных плитках. В нейтральной тёмной теме плитки тёмные, поэтому текст светлый;
    /// внутри прежних пастельных плиток схема принудительно светлая, и цвет остаётся тёмным.
    static let bloomAuraText = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark && DarkTheme.graphite
            ? UIColor(hex: 0xE4E4EA)
            : UIColor(red: 0.227, green: 0.165, blue: 0.2, alpha: 1)
    })
    // MARK: Палитра 27.12 (утверждена): аква, мята, лаванда, светлое золото, чернила.
    // Менять цвета интерфейса здесь. В тёмной теме подложка кружка — тот же тон примерно на 20%
    // поверх тёмной карточки #231E33 (записан уже смешанным, непрозрачным), значок — светлый тон.

    /// Аква, основной.
    /// Ручка ползунков: белая днём, молочная ночью (на цвете карточки она пропадала, R16-1).
    static let bloomKnob = Color(light: 0xFFFFFF, dark: 0xF1F1EF)
    static let bloomAqua = Color(hex: 0x85D0D1)
    /// Аква насыщеннее: линии графиков, дорожки.
    static let bloomAquaLine = Color(hex: 0x62C8CB)
    /// Самая насыщенная аква: пройденная часть шкалы срока.
    static let bloomAquaDeep = Color(hex: 0x2FA9AD)
    static let bloomAquaSoft = Color(light: 0xDDF1F1, dark: 0x374253)
    /// Мята: акценты вместо лайма (счётчики, «готово»).
    static let bloomMint = Color(hex: 0x93E2BF)
    static let bloomMintSoft = Color(light: 0xDCF5EA, dark: 0x39454F)
    static let bloomMintInk = Color(light: 0x1F8A5B, dark: 0x93E2BF)
    /// Лаванда: Спун, Pro, часть кнопок.
    static let bloomLavender = Color(hex: 0xC9B6FF)
    static let bloomLavenderSoft = Color(light: 0xECE6FD, dark: 0x483F60)
    static let bloomLavenderInk = Color(light: 0x6A4FD0, dark: 0xC9B6FF)
    /// Светлое золото: второй цвет в профиле.
    static let bloomGold = Color(hex: 0xF5EBC8)
    static let bloomGoldSoft = Color(light: 0xFBF5DF, dark: 0x49434E)
    static let bloomGoldInk = Color(light: 0xB59A45, dark: 0xF5EBC8)
    /// Чернила палитры (текст на светлых плитках, метка «Срочно»). Не переключаются с темой.
    static let bloomPaletteInk = Color(hex: 0x16141C)
    /// Концы мягкого градиента «вода» (плашка Pro, цветные плитки светлой темы).
    static let bloomWaterStart = Color(hex: 0xDDF1F1)
    static let bloomWaterEnd = Color(hex: 0xE4E9FB)

    /// Акцент «готово» (галочка «Использовано», «Отменить», скидка): днём мята, ночью прежний лайм.
    static let bloomAccent = Color(light: 0x93E2BF, dark: DarkTheme.limeHex)
    static let bloomAccentText = Color(light: 0x16141C, dark: DarkTheme.limeTextHex)
    /// ≤7 дней, метка «Срочно»: днём чернила с белым текстом, ночью прежний лайм.
    /// «Срочно»: днём тёмная плашка с белым текстом, в тёмной теме наоборот (решение 01.01).
    static let bloomUrgent = Color(light: 0x16141C, dark: 0xF4F4F2)
    static let bloomUrgentText = Color(light: 0xFFFFFF, dark: 0x16141C)
    /// Значок на главной кнопке (галочка «Использовано сегодня»): мята на чёрной днём,
    /// ночью на молочной кнопке — тёмная оливка (контраст ~4:1).
    static let bloomActionAccent = Color(light: 0x93E2BF, dark: 0x4F6A00)
    /// Срок вышел: плашка в обеих темах (решение 01.01), днём бледно-красная.
    static let bloomExpBG = Color(light: Color(hex: 0xFCE8E4), dark: Color(hex: 0x3B2022))
    static let bloomExpText = Color(light: 0xB3261E, dark: 0xFF8E84)
    /// Заглушка под фото.
    static let bloomPlate = Color(light: 0xF2F2F4, dark: DarkTheme.pick(0x2A292C, 0x2D2740))
    /// Активная вкладка: лавандовый Спуна.
    static let bloomTabActive = Color(light: 0x6A4FD0, dark: 0xF1ECFF)
    /// Подложка неактивной главной кнопки.
    static let bloomDisabled = Color(light: 0xE4E6E9, dark: DarkTheme.pick(0x343337, 0x383150))
    static let bloomChevron = Color(light: 0x9A97A3, dark: DarkTheme.pick(0x6F6C72, 0x786F92))
    /// Сердечко: включено — красное, выключено — серый контур.
    static let heartOn = Color(hex: 0xFF3B5C)
    static let heartOff = Color(light: 0xC7C7CC, dark: DarkTheme.pick(0x56545A, 0x5C5374))
    /// Пустая точка оценки.
    static let dotEmpty = Color(light: 0xE5E5EA, dark: DarkTheme.pick(0x39373C, 0x3D3554))
    /// Точка «есть новое» на круглой кнопке: днём насыщенная аква, ночью прежний коралл.
    static let bloomDot = Color(light: 0x2FA9AD, dark: 0xFF6A4D)
    /// Текст и значки на bloomInk (выбранный чип, сегмент): белый / почти чёрный.
    static let bloomOnInk = Color(light: 0xFFFFFF, dark: DarkTheme.pick(0x141315, 0x161321))
    /// Главная кнопка и «+»: чёрные в светлой теме; в тёмной — светлая инверсия или лайм.
    static let bloomAction = Color(light: 0x16151C, dark: DarkTheme.actionHex)
    static let bloomOnAction = Color(light: 0xFFFFFF,
                                     dark: DarkTheme.actionInkHex)
    /// Выбранная капсула в светлом переключателе (белая днём, на ступень светлее карточки ночью).
    static let bloomPill = Color(light: 0xFFFFFF, dark: DarkTheme.pick(0x3A393D, 0x3D3554))
    /// Тень карточек: в тёмной теме не нужна.
    static let bloomShadow = Color(light: Color(hex: 0x1E1932), dark: .clear)
    /// Тонкий светлый контур плиток и стекла: в тёмной теме еле заметный.
    static let bloomHairline = Color(light: Color.white.opacity(0.7), dark: Color.white.opacity(0.08))
    /// Подложка светлого переключателя («Светлые / Тёмные», «Все / Уход / Косметичка»).
    static let bloomSwitchTrack = Color(light: 0xEBF0F0, dark: DarkTheme.pick(0x2A292C, 0x2D2740))
    /// Тёмная аква для значков категорий на полке; в тёмной теме светлая аква.
    static let bloomAquaInk = Color(light: 0x1F7F83, dark: 0x85D0D1)
    /// Значок на пастельном кружке и иконка заглушки.
    static let bloomPlateIcon = Color(light: 0xA9A6B2, dark: DarkTheme.pick(0x69666C, 0x70678A))

    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

// MARK: - Оттенки кружков со значками

/// Палитра 27.12: кружок со значком бывает аква, мятный, лавандовый, золотой или нейтральный.
enum BloomTint: CaseIterable {
    case aqua, mint, lavender, gold, neutral

    /// Подложка кружка.
    var soft: Color {
        switch self {
        case .aqua: .bloomAquaSoft
        case .mint: .bloomMintSoft
        case .lavender: .bloomLavenderSoft
        case .gold: .bloomGoldSoft
        case .neutral: .bloomLine
        }
    }

    /// Значок на кружке.
    var ink: Color {
        switch self {
        case .aqua: .bloomAquaInk
        case .mint: .bloomMintInk
        case .lavender: .bloomLavenderInk
        case .gold: .bloomGoldInk
        case .neutral: .bloomInk
        }
    }

    static func stable(for key: String) -> BloomTint {
        let all: [BloomTint] = [.aqua, .mint, .lavender, .gold]
        let sum = key.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return all[abs(sum) % all.count]
    }
}

// MARK: - Фон и карточки

struct BloomBackground: View {
    var body: some View { Color.bloomCanvas.ignoresSafeArea() }
}

private struct BloomCardModifier: ViewModifier {
    var radius: CGFloat
    var padding: CGFloat
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .bloomSurface(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .bloomCardShadow()
    }
}

extension View {
    func bloomCard(radius: CGFloat = 24, padding: CGFloat = 16) -> some View {
        modifier(BloomCardModifier(radius: radius, padding: padding))
    }

    /// Очень мягкая тень белой карточки (27.12: 0 2 10, около 4% чёрного). В тёмной теме тени нет.
    func bloomCardShadow() -> some View {
        shadow(color: Color.bloomShadow.opacity(0.04), radius: 5, y: 2)
    }

    /// Белая поверхность карточки, чипа или круглой кнопки с тонкой линией #E6ECEC по краю (светлая тема).
    func bloomSurface<S: InsettableShape>(_ shape: S) -> some View {
        background(Color.bloomCard, in: shape)
            .overlay(shape.strokeBorder(Color.bloomCardLine, lineWidth: 1).allowsHitTesting(false))
    }
}

// MARK: - Аура-плитки

/// Стиль ауры: тёплая (коралл/розовый/сирень) или холодная (лайм/мята/голубой).
enum BloomShader {
    /// Главная: коралл справа, сирень снизу справа, голубое пятно сверху слева, персик снизу.
    case warm
    /// Высокая плитка «Уход»: свечение по центру.
    case tall
    /// Небольшая плитка карточки.
    case compact
    /// «Косметичка»: лайм + мята + голубой.
    case cool
    /// Pro: сирень и голубой, без коралла (коралл значит «срочно»).
    case lilac
    /// «Все средства» (r9): мягкий голубой с каплей сирени — из той же семьи, что голубые пятна других аур.
    case sky
}

private struct AuraSpot {
    var x: CGFloat, y: CGFloat, rx: CGFloat, ry: CGFloat
    var color: Color
}

/// Размытое многоцветное свечение (как radial-gradient + blur в макете).
struct AuraBackground: View {
    var style: BloomShader
    @Environment(\.colorScheme) private var scheme

    private var base: Color {
        switch style {
        case .cool: Color(hex: 0xF0FAF2)
        case .lilac: Color(hex: 0xF1EDFF)
        case .sky: Color(hex: 0xEAF1FF)
        default: Color(hex: 0xFFE8EE)
        }
    }

    private var spots: [AuraSpot] {
        switch style {
        case .warm:
            [AuraSpot(x: 0.30, y: 1.00, rx: 0.50, ry: 0.60, color: Color(hex: 0xFFBE96, opacity: 0.6)),
             AuraSpot(x: 0.02, y: 0.04, rx: 0.40, ry: 0.60, color: Color(hex: 0x7A96FF, opacity: 0.55)),
             AuraSpot(x: 1.00, y: 0.96, rx: 0.48, ry: 0.70, color: Color(hex: 0xAA82FF, opacity: 0.9)),
             AuraSpot(x: 0.72, y: 0.50, rx: 0.48, ry: 0.62, color: Color(hex: 0xFF6FA0, opacity: 0.95)),
             AuraSpot(x: 0.76, y: 0.52, rx: 0.26, ry: 0.38, color: Color(hex: 0xFF6A4D))]
        case .tall:
            [AuraSpot(x: 0.00, y: 0.00, rx: 0.60, ry: 0.34, color: Color(hex: 0x7A96FF, opacity: 0.5)),
             AuraSpot(x: 1.00, y: 1.00, rx: 0.70, ry: 0.40, color: Color(hex: 0xAA82FF, opacity: 0.9)),
             AuraSpot(x: 0.50, y: 0.56, rx: 0.70, ry: 0.44, color: Color(hex: 0xFF6FA0, opacity: 0.95)),
             AuraSpot(x: 0.56, y: 0.58, rx: 0.34, ry: 0.26, color: Color(hex: 0xFF6A4D))]
        case .compact:
            [AuraSpot(x: 0.00, y: 0.00, rx: 0.50, ry: 0.60, color: Color(hex: 0x7A96FF, opacity: 0.5)),
             AuraSpot(x: 1.00, y: 1.00, rx: 0.60, ry: 0.70, color: Color(hex: 0xAA82FF, opacity: 0.9)),
             AuraSpot(x: 0.70, y: 0.50, rx: 0.60, ry: 0.70, color: Color(hex: 0xFF6FA0, opacity: 0.95)),
             AuraSpot(x: 0.74, y: 0.46, rx: 0.30, ry: 0.40, color: Color(hex: 0xFF6A4D))]
        case .cool:
            [AuraSpot(x: 0.06, y: 0.00, rx: 0.50, ry: 0.60, color: Color(hex: 0x82A0FF, opacity: 0.6)),
             AuraSpot(x: 0.70, y: 0.70, rx: 0.55, ry: 0.60, color: Color(hex: 0x6EE0BE, opacity: 0.85)),
             AuraSpot(x: 0.62, y: 0.62, rx: 0.34, ry: 0.40, color: Color(hex: 0xB8F06A))]
        case .lilac:
            [AuraSpot(x: 0.04, y: 0.02, rx: 0.50, ry: 0.70, color: Color(hex: 0x86A6FF, opacity: 0.6)),
             AuraSpot(x: 0.96, y: 0.96, rx: 0.58, ry: 0.70, color: Color(hex: 0xA98BFF, opacity: 0.85)),
             AuraSpot(x: 0.70, y: 0.36, rx: 0.42, ry: 0.55, color: Color(hex: 0xD4C2FF, opacity: 0.9)),
             AuraSpot(x: 0.28, y: 0.92, rx: 0.40, ry: 0.50, color: Color(hex: 0xB9D2FF, opacity: 0.7))]
        case .sky:
            [AuraSpot(x: 0.02, y: 0.04, rx: 0.46, ry: 0.70, color: Color(hex: 0xA9E4FF, opacity: 0.75)),
             AuraSpot(x: 0.72, y: 0.62, rx: 0.56, ry: 0.70, color: Color(hex: 0x7FA2FF, opacity: 0.85)),
             AuraSpot(x: 0.98, y: 0.10, rx: 0.36, ry: 0.50, color: Color(hex: 0xC4B4FF, opacity: 0.6)),
             AuraSpot(x: 0.66, y: 0.66, rx: 0.26, ry: 0.36, color: Color(hex: 0x6C8CFF, opacity: 0.8))]
        }
    }

    var body: some View {
        GeometryReader { geo in
            // Свечение строится на области на 30 pt шире плитки, как inset:-30px в макете.
            let w = geo.size.width + 60, h = geo.size.height + 60
            ZStack(alignment: .topLeading) {
                base
                ForEach(Array(spots.enumerated()), id: \.offset) { _, s in
                    Rectangle()
                        .fill(EllipticalGradient(colors: [s.color, s.color.opacity(0)], center: .center,
                                                 startRadiusFraction: 0, endRadiusFraction: 0.5))
                        .frame(width: w * s.rx * 2, height: h * s.ry * 2)
                        .position(x: w * s.x, y: h * s.y)
                }
            }
            .frame(width: w, height: h)
            .blur(radius: style == .cool ? 20 : 22)
            .offset(x: -30, y: -30)
        }
        // r19: края размытия прозрачные — на тёмном фоне они давали тёмную виньетку.
        // Ночью под свечением лежит ровная пастельная основа, края плитки остаются светлыми.
        .background { if scheme == .dark { base } }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Внутри прежней пастельной плитки тёмной темы: её содержимое рисуется как раньше
/// (лаймовая метка, тёмная шкала), хотя окружение у него принудительно светлое.
private struct LegacyTileKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var bloomLegacyTile: Bool {
        get { self[LegacyTileKey.self] }
        set { self[LegacyTileKey.self] = newValue }
    }
}

extension BloomShader {
    /// Светлая тема (27.12): вместо цветных аур — мягкий двухцветный градиент из палитры.
    var lightGradient: [Color] {
        switch self {
        case .warm, .compact, .sky: [.bloomWaterStart, .bloomWaterEnd]
        case .cool: [Color(hex: 0xDCF5EA), .bloomWaterStart]
        case .lilac, .tall: [Color(hex: 0xECE6FD), .bloomWaterEnd]
        }
    }
}

extension BloomShader {
    /// Нейтральная тёмная тема (28.12): те же аква, мята и лаванда, только темнее, под светлый текст.
    var nightGradient: [Color] {
        switch self {
        case .warm, .compact, .sky: [Color(hex: 0x1F6870), Color(hex: 0x34508A)]
        case .cool: [Color(hex: 0x226A52), Color(hex: 0x1F6870)]
        case .lilac, .tall: [Color(hex: 0x5A4B9C), Color(hex: 0x305A86)]
        }
    }
}

/// Цветная плитка. Светлая тема: мягкий градиент палитры и тёмный текст. Тёмная тема: прежние ауры.
struct ShaderTile<Content: View>: View {
    var shader: BloomShader = .warm
    var radius: CGFloat = 30
    var padding: CGFloat = 18
    var neon = false
    /// r20: принудительно новая (true) или прежняя (false) плитка; nil — по правилу `R20.uses`. Только тёмная тема.
    var r20: Bool? = nil
    @ViewBuilder var content: () -> Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if scheme == .light { lightBody(shape) }
        else if DarkTheme.graphite { graphiteBody(shape) }
        else if !(r20 ?? R20.uses(shader)) { oldBody(shape) } else {
            // r20: цвета плиток основательницы, светлый ободок изнутри по краю, без цветных теней снаружи.
            content()
                .foregroundStyle(Color.bloomInk)
                .environment(\.colorScheme, shader.r20LightText ? .dark : .light)
                .environment(\.bloomLegacyTile, true)
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(R20TileBackground(style: shader))
                .clipShape(shape)
                .contentShape(shape)
                .overlay(R20Rim(shape: shape))
                .shadow(color: Color.bloomShadow.opacity(0.06), radius: 10, y: 5)
        }
    }

    /// 28.12, нейтральная тёмная тема: вместо пастельных аур тёмные цвета той же палитры.
    private func graphiteBody(_ shape: RoundedRectangle) -> some View {
        content()
            .foregroundStyle(Color.bloomInk)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: shader.nightGradient, startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(shape)
            .contentShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func lightBody(_ shape: RoundedRectangle) -> some View {
        content()
            .foregroundStyle(Color.bloomInk)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: shader.lightGradient, startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(shape)
            .contentShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.7), lineWidth: 1))
            .bloomCardShadow()
    }

    @ViewBuilder private func oldBody(_ shape: RoundedRectangle) -> some View {
        let dark = scheme == .dark
        content()
            .foregroundStyle(Color.bloomInk)
            // Тёмная тема: плитка — пастельный островок, текст внутри тёмный, как днём.
            .environment(\.colorScheme, .light)
            .environment(\.bloomLegacyTile, true)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                AuraBackground(style: shader)
                    // Тёмная тема (r19, вариант а): без виньетки, цвета прежние, лёгкое приглушение.
                    .overlay { if dark { Color.bloomCanvas.opacity(0.22) } }
                    .allowsHitTesting(false)
            }
            .clipShape(shape)
            // Аура шире плитки: без этого невидимые края перехватывали нажатия соседних кнопок (BUG-01/02).
            .contentShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(dark ? 0.06 : 0.7), lineWidth: 1))
            // В тёмной теме без цветного свечения и тени — только плоская пастель.
            .shadow(color: dark ? .clear : (neon ? glow.opacity(0.14) : Color.bloomShadow.opacity(0.06)),
                    radius: neon ? 18 : 10, y: neon ? 0 : 5)
    }

    private var glow: Color {
        switch shader {
        case .cool: Color(hex: 0x5AC896)
        case .lilac: Color(hex: 0x8C7BFF)
        case .sky: Color(hex: 0x6C8CFF)
        default: Color(hex: 0xFF6278)
        }
    }
}

/// Штрих-шкала: прошедшее — насыщенная аква, метка — чернила, остаток — светлые штрихи.
/// На цветной плитке остаток белый, на белой карточке (`onCard`) — светло-серый.
struct TickRuler: View {
    /// 0...1 — где стоит метка.
    var mark: Double
    var gap: CGFloat = 5
    /// Шкала лежит на белой карточке: белые штрихи остатка были бы не видны.
    var onCard = false
    @Environment(\.bloomLegacyTile) private var legacy

    private var past: Color { legacy ? Color.bloomInk.opacity(0.35) : Color(light: 0x2FA9AD, dark: 0x85D0D1) }
    private var rest: Color {
        if legacy { return Color.white.opacity(0.75) }
        return onCard ? Color(light: Color(hex: 0xDDE3E3), dark: Color.white.opacity(0.32)) : Color.white.opacity(0.9)
    }

    var body: some View {
        GeometryReader { geo in
            let step = 1.5 + gap
            let count = max(Int((geo.size.width + gap) / step), 2)
            let markIndex = Int((Double(count - 1) * min(max(mark, 0), 1)).rounded())
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(0..<count, id: \.self) { i in
                    if i == markIndex {
                        RoundedRectangle(cornerRadius: 1).fill(Color.bloomInk).frame(width: 2, height: 22)
                    } else {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(i < markIndex ? past : rest)
                            .frame(width: 1.5, height: 14)
                    }
                }
            }
            .frame(width: geo.size.width, height: 22, alignment: .bottomLeading)
        }
        .frame(height: 22)
        .accessibilityHidden(true)
    }
}

// MARK: - Точечные цифры (как шрифт Doto)

/// Число квадратными точками по матрице 5×7. `size` — высота цифры.
struct DotNumber: View {
    var text: String
    var size: CGFloat = 40
    var color: Color = .bloomInk

    private static let glyphs: [Character: [String]] = [
        "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
        "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
        "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
        "3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
        "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
        "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
        "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
        "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
        "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
        "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
        "-": ["000", "000", "000", "111", "000", "000", "000"],
        ",": ["0", "0", "0", "0", "0", "1", "1"],
        ".": ["0", "0", "0", "0", "0", "0", "1"],
        // Разделитель тысяч в «15 900»: пустой столбец (плюс обычные промежутки между цифрами).
        " ": ["0", "0", "0", "0", "0", "0", "0"],
        "\u{00A0}": ["0", "0", "0", "0", "0", "0", "0"],
        "\u{202F}": ["0", "0", "0", "0", "0", "0", "0"],
    ]

    private var cell: CGFloat { size / 7 }
    private var glyphList: [[String]] { text.compactMap { Self.glyphs[$0] } }

    private var width: CGFloat {
        let cols = glyphList.reduce(0) { $0 + ($1.first?.count ?? 0) } + max(glyphList.count - 1, 0)
        return CGFloat(cols) * cell
    }

    var body: some View {
        Canvas { ctx, _ in
            let dot = cell * 0.8
            var x: CGFloat = 0
            for g in glyphList {
                for (r, row) in g.enumerated() {
                    for (c, ch) in row.enumerated() where ch == "1" {
                        let rect = CGRect(x: x + CGFloat(c) * cell, y: CGFloat(r) * cell, width: dot, height: dot)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: dot * 0.12), with: .color(color))
                    }
                }
                x += CGFloat((g.first?.count ?? 0) + 1) * cell
            }
        }
        .frame(width: width, height: size)
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

// MARK: - Сроки: одно правило цвета на всё приложение

enum ExpiryTone {
    case soon, month, expired, neutral

    /// ≤7 дней — тёмный чип (ночью лаймовый), 8–30 — нейтральный текст, вышел — красный текст.
    init(days: Int?) {
        guard let days else { self = .neutral; return }
        if days < 0 { self = .expired }
        else if days <= 7 { self = .soon }
        else if days <= 30 { self = .month }
        else { self = .neutral }
    }

    var background: Color {
        switch self {
        case .soon: .bloomUrgent
        case .expired: .bloomExpBG
        case .month, .neutral: .clear
        }
    }

    var foreground: Color {
        switch self {
        case .soon: .bloomUrgentText
        case .expired: .bloomExpText
        case .month, .neutral: .bloomMuted
        }
    }
}

extension Product {
    var expiryTone: ExpiryTone { ExpiryTone(days: daysUntilExpiry) }

    /// Короткая подпись срока для чипа: «5 дн», «Срок вышел 3 дек», «Не вскрыто».
    var expiryChipText: String {
        if let days = daysUntilExpiry {
            if days < 0, let date = effectiveExpiry { return "Срок вышел \(BloomFormat.dayMonthShort(date))" }
            if days == 0 { return "Сегодня" }
            if days <= 30, let date = effectiveExpiry { return "\(days) дн · до \(BloomFormat.dayMonthShort(date))" }
            if let date = effectiveExpiry { return "до \(BloomFormat.untilShort(date))" }
        }
        return isOpened ? "Без срока" : "Не вскрыто"
    }
}

enum BloomFormat {
    private static let ru = Locale(identifier: "ru_RU")

    static func dayMonthShort(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = ru; f.dateFormat = "d MMM"
        return f.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    /// Срок «до …»: с годом, если он не текущий («8 нояб 2027»).
    static func untilShort(_ date: Date, now: Date = .now) -> String {
        let sameYear = Calendar.current.component(.year, from: date) == Calendar.current.component(.year, from: now)
        return sameYear ? dayMonthShort(date) : dayMonthShort(date) + " \(Calendar.current.component(.year, from: date))"
    }

    static func dayMonth(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = ru; f.dateFormat = "d MMMM"
        return f.string(from: date)
    }

    /// QA V14: с годом, если год не текущий («15 сент 2027»).
    /// Единый формат даты с годом: «19 дек. 2026» (без «г.»). Со временем — «18 апр. 2027, 10:00» (QA W8).
    static func dayMonthShortYear(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = ru; f.dateFormat = "d MMM yyyy"
        return f.string(from: date)
    }

    static func dayMonthYear(_ date: Date) -> String { dayMonthShortYear(date) }

    /// «сегодня», «вчера», «5 дней назад» — для строки «Последний раз».
    static func daysAgo(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case ...0: return "сегодня"
        case 1: return "вчера"
        default: return "\(days) \(Self.days(days)) назад"
        }
    }

    static func dateTime(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = ru; f.dateFormat = "d MMM yyyy, HH:mm"
        return f.string(from: date)
    }

    static func weekdayDate(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = ru; f.dateFormat = "EEEE, d MMMM"
        let s = f.string(from: date)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    /// «1 средство», «2 средства», «5 средств».
    static func products(_ n: Int) -> String { "\(n) \(plural(n, "средство", "средства", "средств"))" }
    static func days(_ n: Int) -> String { plural(n, "день", "дня", "дней") }
    /// QA X17: «У 1 средства вышел срок», «У 2 средств…» — родительный падеж.
    static func expiredCount(_ n: Int) -> String {
        let word = (abs(n) % 10 == 1 && abs(n) % 100 != 11) ? "средства" : "средств"
        return "У \(n) \(word) вышел срок"
    }

    static func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let n10 = abs(n) % 10, n100 = abs(n) % 100
        if n10 == 1 && n100 != 11 { return one }
        if (2...4).contains(n10) && !(12...14).contains(n100) { return few }
        return many
    }
}

/// Чип срока: тёмный «5 дн» (ночью лаймовый), нейтральный текст «12 дн», красная плашка «Срок вышел».
struct ExpiryChip: View {
    var tone: ExpiryTone
    var text: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.bloomLegacyTile) private var legacy

    var body: some View {
        // Срок вышел: плашка в обеих темах (решение 01.01).
        let filled = tone == .soon || tone == .expired
        Text(text)
            .font(.app(size: 13, weight: .medium))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .padding(.horizontal, filled ? 11 : 2)
            .frame(height: 28)
            .background(filled ? background : Color.clear, in: Capsule())
    }

    private var background: Color {
        guard legacy else { return tone.background }
        switch tone {
        case .soon: return Color(hex: DarkTheme.limeHex)
        case .expired: return Color(hex: 0xFFE6E1)
        default: return .clear
        }
    }

    private var foreground: Color {
        guard legacy, tone == .soon else { return tone.foreground }
        return Color(hex: DarkTheme.limeTextHex)
    }
}

// MARK: - Иконки, чипы, кнопки

/// Плоская пастельная иконка: мягкий круг + линейный символ.
struct SoftIcon: View {
    var systemName: String
    var tint: BloomTint
    var size: CGFloat = 36
    var body: some View {
        // r20/r22: «сочнее» — см. R20Tiles.swift.
        R20IconCircle(systemName: systemName, tint: tint, size: size)
            .accessibilityHidden(true)
    }
}

struct BloomChip: View {
    var title: String
    var isOn: Bool
    var action: () -> Void = {}
    var body: some View {
        Button {
            action()
            Haptics.selection()
        } label: {
            Text(title)
                .font(.app(size: 15, weight: isOn ? .semibold : .regular))
                .foregroundStyle(isOn ? Color.bloomOnInk : Color.bloomInk)
                .padding(.horizontal, 16)
                .frame(height: 38)
                .background(isOn ? Color.bloomInk : Color.bloomCard, in: Capsule())
                .overlay(Capsule().strokeBorder(isOn ? Color.clear : Color.bloomCardLine, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Сегментированный переключатель: белая капсула, выбранное в акве (r47).
struct BloomSegmented<T: Hashable>: View {
    var options: [(T, String)]
    @Binding var selection: T
    /// Сегменты с маленьким замком (Pro): выбрать можно — экран сам покажет заглушку.
    var locked: Set<T> = []
    /// Все подписи одного размера: если 15 не помещается, уменьшаются вместе, а длинной достаётся больше места.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar(size: 15, fixed: true)
            bar(size: 14, fixed: true)
            bar(size: 13, fixed: true)
            // Узкое место (рядом кнопка меток): сначала сжимаем поля, размер у всех подписей остаётся общим.
            bar(size: 13, fixed: true, inset: 5)
            bar(size: 12, fixed: true, inset: 4)
            bar(size: 12, fixed: true, inset: 2)
            bar(size: 11, fixed: true, inset: 2)
            bar(size: 12, fixed: false)
        }
        .padding(4)
        .bloomSurface(Capsule())
        .bloomCardShadow()
    }

    private func bar(size: CGFloat, fixed: Bool, inset: CGFloat = 9) -> some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                Button {
                    if selection != value { Haptics.selection() }
                    withAnimation(.snappy) { selection = value }
                } label: {
                    HStack(spacing: 4) {
                        Text(title)
                            .font(.app(size: size, weight: selection == value ? .semibold : .regular))
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .fixedSize(horizontal: fixed, vertical: false)
                        if locked.contains(value) {
                            Image(systemName: "lock.fill").font(.system(size: 10, weight: .semibold))
                                .accessibilityLabel("Pro")
                        }
                    }
                        .foregroundStyle(selection == value ? MarkPalette.aqua.ink : Color.bloomMuted)
                        .padding(.horizontal, fixed ? inset : 2)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(selection == value ? MarkPalette.aqua.soft : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == value ? .isSelected : [])
            }
        }
    }
}

/// Тот же переключатель, компактный (r47): белая капсула, выбранное в акве.
struct BloomSwitch<T: Hashable>: View {
    var options: [(T, String)]
    @Binding var selection: T
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var barWidth: CGFloat = 0

    /// При крупном шрифте подписи одного размера и не упираются в край сегмента (R14-8).
    private var isLargeType: Bool { typeSize > .large }
    private func labelFont(_ weight: Font.Weight) -> Font {
        guard isLargeType, barWidth > 0, !options.isEmpty else { return .app(size: 14, weight: weight) }
        let segment: CGFloat = (barWidth - 6) / CGFloat(options.count) - 16
        return .appFitting(size: 14, weight: weight, titles: options.map(\.1), width: segment)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, title in
                let on = selection == value
                Button {
                    if !on { Haptics.selection() }
                    withAnimation(.snappy) { selection = value }
                } label: {
                    Text(title).font(labelFont(on ? .semibold : .medium))
                        .foregroundStyle(on ? MarkPalette.aqua.ink : Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, isLargeType ? 8 : 0)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(on ? MarkPalette.aqua.soft : .clear, in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { barWidth = $0 }
        .bloomSurface(Capsule())
        .bloomCardShadow()
    }
}

struct BloomPrimaryButtonStyle: ButtonStyle {
    /// false: выключенная кнопка сохраняет обычный вид (идёт покупка).
    var dimsWhenDisabled = true

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, dims: dimsWhenDisabled)
    }

    /// Неактивная кнопка спокойная серая с читаемым текстом, а не полупрозрачная чёрная (R18-8).
    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let dims: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let off = dims && !isEnabled
            configuration.label
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(off ? Color.bloomMuted : Color.bloomOnAction)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(off ? Color.bloomDisabled : Color.bloomAction, in: Capsule())
                .shadow(color: Color.bloomShadow.opacity(off ? 0 : 0.22), radius: 12, y: 8)
                .opacity(configuration.isPressed ? 0.85 : 1)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
        }
    }
}

/// Белая круглая кнопка 44 pt (назад, колокольчик, «…»).
struct RoundIconButton: View {
    var systemName: String
    var label: String
    var showsDot = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            RoundIconLabel(systemName: systemName, showsDot: showsDot)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct RoundIconLabel: View {
    var systemName: String
    var showsDot = false
    var color: Color = .bloomInk
    /// В шапке карточки — стеклянный круг (кнопки читаются на любом фото).
    @Environment(\.headerGlass) private var glass
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(color)
            .frame(width: 44, height: 44)
            .modifier(GlassCircleBackground(enabled: glass))
            .overlay(alignment: .topTrailing) {
                if showsDot {
                    Circle().fill(Color.bloomDot)
                        .overlay(Circle().stroke(Color.bloomCard, lineWidth: 1.5))
                        .frame(width: 9, height: 9).offset(x: -9, y: 9)
                }
            }
            .contentShape(Circle())
    }
}

/// Место под фото средства: фото пользователя или нейтральная светлая заглушка с иконкой.
/// Никаких цветных подложек и персонажей.
struct ProductThumb: View {
    var product: Product?
    var tint: BloomTint = .lavender
    var size: CGSize
    var radius: CGFloat = 18
    var showsBackdrop = true

    var body: some View {
        ZStack {
            showsBackdrop ? Color.bloomPlate : Color.bloomCard
            if let data = product?.photoData, let ui = UIImage(data: data) {
                WholeProductPhoto(data: data, image: ui)
            } else {
                TypeIcon(name: product?.typeSymbol ?? "type-serum", size: min(size.width, size.height) * 0.3, weight: .light)
                    .foregroundStyle(Color.bloomPlateIcon)
                    // VoiceOver: тип средства по-русски, а не имя системного значка (QA W6).
                    .accessibilityLabel(product.map { $0.hasCategory ? $0.typeTitle : "Средство" } ?? "Средство")
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Заголовок экрана крупным Playfair с подписью.
struct BloomTitle: View {
    var title: String
    var subtitle: String?
    var eyebrow: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let eyebrow {
                Text(eyebrow).font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
            }
            Text(title).font(.app(size: 34, weight: .medium)).foregroundStyle(Color.bloomInk)
                .lineLimit(2).minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Строка списка с иконкой и шевроном.
struct BloomRow<Trailing: View>: View {
    var icon: String
    var tint: BloomTint
    var title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            SoftIcon(systemName: icon, tint: tint, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                if let subtitle {
                    Text(subtitle).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                }
            }
            Spacer(minLength: 8)
            trailing()
            Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - Нижнее меню: лёгкое стекло, подписи, чёрная «+»

/// r24, вариант B: Главная · Полка · [+] · Любимое · Профиль. «Бренды» ушли в Профиль и фильтр полки.
enum BloomTab: Int, CaseIterable {
    case home, shelf, favorites, profile

    var title: String {
        switch self {
        case .home: "Главная"
        case .shelf: "Полка"
        case .favorites: "Любимое"
        case .profile: "Профиль"
        }
    }

    var icon: String {
        switch self {
        case .home: "house"
        case .shelf: "square.grid.2x2"
        case .favorites: "heart"
        case .profile: "person.crop.circle"
        }
    }

    var activeIcon: String {
        switch self {
        case .home: "house.fill"
        case .shelf: "square.grid.2x2.fill"
        case .favorites: "heart.fill"
        case .profile: "person.crop.circle.fill"
        }
    }
}

struct BloomTabBar: View {
    @Binding var selection: BloomTab
    var onAdd: () -> Void
    /// Любое нажатие на вкладку (и повторное): открыть её корень.
    var onTap: (BloomTab) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Дизайн r9 (как в iOS 26/27): линза — капля жидкого стекла. По нажатию она перетекает к вкладке,
    /// а по панели её можно вести пальцем. Через чёрную «+» линза не ползёт поверх: сжимается,
    /// ныряет под кнопку и раскрывается с другой стороны.
    @State private var dragX: CGFloat?
    @State private var squashed = false
    @State private var lifted = false
    /// Радужная кромка линзы: вспыхивает при переходе и пока линзу ведут пальцем (решение 30.12).
    @State private var glow = 0.0
    @State private var glowRun = 0

    private let plusWidth: CGFloat = 64
    private let inset: CGFloat = 6

    /// Только для снимков: `-tab-lens-x 0…1` — линза замирает под пальцем в этой точке панели.
    private static let debugLensX: CGFloat? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-tab-lens-x"), i + 1 < args.count, let v = Double(args[i + 1]) else { return nil }
        return CGFloat(v)
    }()

    var body: some View {
        let row = GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                lens(width: width)
                HStack(spacing: 0) {
                    item(.home, width: width); item(.shelf, width: width)
                    NeonPlusButton(action: onAdd).frame(width: plusWidth)
                    item(.favorites, width: width); item(.profile, width: width)
                }
                .padding(.horizontal, inset)
                .frame(height: 68)
            }
            .contentShape(Capsule())
            .simultaneousGesture(dragGesture(width: width))
        }
        .frame(height: 68)

        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer {
                    // Ночью стекло чуть темнее: над светлыми фото подписи терялись (R21-1).
                    // Чистое жидкое стекло, как у системных панелей: содержимое под ним переливается (решение 30.12).
                    row
                        .glassEffect(.regular.tint(Color(light: Color.clear, dark: Color(hex: 0x141416, opacity: 0.5))), in: Capsule())
                }
            } else {
                row
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.75), lineWidth: 0.6))
            }
        }
        .shadow(color: Color.bloomShadow.opacity(0.08), radius: 14, y: 6)
        .padding(.horizontal, 16)
        .task {
            // Только для видео: `-tab-demo` — сама нажимает вкладки и ведёт линзу «пальцем».
            guard ProcessInfo.processInfo.arguments.contains("-tab-demo") else { return }
            let width = UIScreen.main.bounds.width - 32
            func pause(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
            await pause(1.2)
            while !Task.isCancelled {
            for tab in [BloomTab.shelf, .favorites, .profile, .home] {
                move(to: tab, width: width); await pause(1.1)
            }
            // Ведём пальцем от «Главной» до «Любимого» и обратно до «Полки».
            let path: [CGFloat] = Array(stride(from: center(of: .home, width: width), through: center(of: .profile, width: width), by: 6))
            withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) { lifted = true; dragX = path.first }
            for x in path {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) { dragX = x; squashed = isOverPlus(x, width: width) }
                await pause(0.02)
            }
            await pause(0.3)
            for x in path.reversed() where x >= center(of: .shelf, width: width) {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) { dragX = x; squashed = isOverPlus(x, width: width) }
                await pause(0.02)
            }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { dragX = nil; lifted = false; squashed = false; selection = .shelf }
            await pause(1.0)
            move(to: .home, width: width)
            await pause(1.2)
            }
        }
        .onAppear {
            if let fraction = Self.debugLensX {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    let width = UIScreen.main.bounds.width - 32
                    lifted = true
                    glow = 1
                    dragX = width * fraction
                    squashed = isOverPlus(dragX!, width: width)
                }
            }
        }
    }

    // MARK: Геометрия

    private func tabWidth(_ width: CGFloat) -> CGFloat { (width - inset * 2 - plusWidth) / 4 }

    private func center(of tab: BloomTab, width: CGFloat) -> CGFloat {
        let w = tabWidth(width)
        let i = CGFloat(tab.rawValue)
        return inset + w * (i + 0.5) + (tab.rawValue >= 2 ? plusWidth : 0)
    }

    private func isOverPlus(_ x: CGFloat, width: CGFloat) -> Bool { abs(x - width / 2) < plusWidth / 2 }

    private func nearest(to x: CGFloat, width: CGFloat) -> BloomTab {
        BloomTab.allCases.min { abs(center(of: $0, width: width) - x) < abs(center(of: $1, width: width) - x) } ?? selection
    }

    /// Вкладка, над которой сейчас линза (при ведении пальцем — под пальцем).
    private func highlighted(width: CGFloat) -> BloomTab {
        guard let dragX else { return selection }
        return nearest(to: dragX, width: width)
    }

    // MARK: Линза

    private func lens(width: CGFloat) -> some View {
        let w = tabWidth(width)
        let x = dragX.map { min(max($0, inset + w / 2), width - inset - w / 2) } ?? center(of: selection, width: width)
        let scale: CGFloat = squashed ? 0.5 : (lifted ? 1.08 : 1)
        return GlassLens(glow: glow)
            .frame(width: w + 4, height: 60)
            .scaleEffect(x: scale * (lifted && !squashed ? 1.06 : 1), y: scale)
            .opacity(squashed ? 0.55 : 1)
            .position(x: x, y: 34)
            .allowsHitTesting(false)
    }

    private func move(to tab: BloomTab, width: CGFloat) {
        // Любое нажатие (и повторное) — корень вкладки; переход линзы — только при смене.
        onTap(tab)
        guard selection != tab else { return }
        let crossesPlus = (selection.rawValue < 2) != (tab.rawValue < 2)
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.15)) { selection = tab }
            return
        }
        flash()
        if crossesPlus {
            withAnimation(.easeIn(duration: 0.12)) { squashed = true }
            withAnimation(.spring(response: 0.46, dampingFraction: 0.78)) { selection = tab }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.6)) { squashed = false }
            }
        } else {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) { selection = tab }
        }
    }

    /// Радуга вспыхивает вместе с движением линзы и гаснет, когда линза встала на место.
    private func flash() {
        guard !reduceMotion else { return }
        glowRun += 1
        let run = glowRun
        withAnimation(.easeOut(duration: 0.12)) { glow = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
            guard run == glowRun, dragX == nil else { return }
            withAnimation(.easeOut(duration: 0.55)) { glow = 0 }
        }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { g in
                // Жест с «+» — не про линзу.
                guard !isOverPlus(g.startLocation.x, width: width) else { return }
                let before = dragX.map { nearest(to: $0, width: width) }
                withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                    lifted = true
                    if !reduceMotion { glow = 1 }
                    dragX = g.location.x
                    squashed = isOverPlus(g.location.x, width: width)
                }
                if before != nearest(to: g.location.x, width: width) { Haptics.selection() }
            }
            .onEnded { g in
                guard dragX != nil else { return }
                var target = nearest(to: g.location.x, width: width)
                if isOverPlus(g.location.x, width: width) { target = g.translation.width > 0 ? .favorites : .shelf }
                onTap(target)
                withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.4, dampingFraction: 0.7)) {
                    dragX = nil
                    lifted = false
                    squashed = false
                    selection = target
                }
                if glow > 0 { flash() }
            }
    }

    private func item(_ tab: BloomTab, width: CGFloat) -> some View {
        let on = highlighted(width: width) == tab
        return Button {
            move(to: tab, width: width)
            Haptics.selection()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: on ? tab.activeIcon : tab.icon)
                    .font(.system(size: 19, weight: on ? .semibold : .regular))
                    .frame(height: 24)
                // При очень крупном шрифте подписи слипаются — оставляем только иконки
                // (названия читает VoiceOver и показывает «большой» вид долгим нажатием).
                if !typeSize.isAccessibilitySize {
                    Text(tab.title).font(.app(size: 12, weight: on ? .semibold : .medium))
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            // Под стеклом бывает пёстрый контент — неактивные подписи темнее прежнего, чтобы читались.
            .foregroundStyle(on ? Color.bloomTabActive : Color(light: 0x26242C, dark: 0xE4E1E8))
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.activeIcon) }
        .accessibilityAddTraits(selection == tab ? .isSelected : [])
    }
}

/// Стеклянная «линза» под активной вкладкой. Стекло — только здесь, на других кнопках его нет.
struct GlassLens: View {
    /// 0 в покое, 1 в движении: по краю капли проходит радуга, как у системного стекла.
    var glow: Double = 0

    var body: some View {
        lens.overlay {
            ZStack {
                Capsule().strokeBorder(Self.rainbow, lineWidth: 7).blur(radius: 5).opacity(0.75)
                Capsule().strokeBorder(Self.rainbow, lineWidth: 1.6)
            }
            .clipShape(Capsule())
            .opacity(glow)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private static let rainbow = AngularGradient(
        colors: [Color(hex: 0xB9A4FF), Color(hex: 0x7CC8FF), Color(hex: 0x7FE8D6), Color(hex: 0xF7E59A),
                 Color(hex: 0xFFB08F), Color(hex: 0xF58FC6), Color(hex: 0xB9A4FF)],
        center: .center, angle: .degrees(-60))

    @ViewBuilder private var lens: some View {
        if #available(iOS 26.0, *) {
            Capsule()
                .fill(LinearGradient(colors: [Color(light: Color(hex: 0xB9A4FF, opacity: 0.30), dark: Color(hex: 0x5B46A8, opacity: 0.62)),
                                              Color(light: Color(hex: 0x9FE0DE, opacity: 0.26), dark: Color(hex: 0x2B6F70, opacity: 0.62))],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .glassEffect(.regular.interactive(), in: Capsule())
                .overlay(Capsule().strokeBorder(Color(light: Color.white.opacity(0.7), dark: Color.white.opacity(0.14)), lineWidth: 0.6))
                .shadow(color: Color.bloomShadow.opacity(0.10), radius: 6, y: 2)
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .background(Capsule().fill(Color.bloomShadow.opacity(0.04)))
                .overlay(alignment: .top) {
                    // тонкий белый блик сверху
                    Capsule()
                        .strokeBorder(LinearGradient(colors: [Color.bloomCard, Color.white.opacity(0)],
                                                     startPoint: .top, endPoint: .center), lineWidth: 1)
                }
                .shadow(color: Color.bloomShadow.opacity(0.10), radius: 6, y: 2)
        }
    }
}

/// Чёрная «+» без ореола.
struct NeonPlusButton: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "plus").font(.system(size: 21, weight: .medium)).foregroundStyle(Color.bloomOnAction)
                .frame(width: 52, height: 52)
                .background(Color.bloomAction, in: Circle())
                .shadow(color: Color.bloomShadow.opacity(0.3), radius: 10, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Добавить средство")
    }
}

// MARK: - Путешествия и отметки использования

extension Product {
    /// Тег, которым средство кладётся в раздел «Путешествия».
    static let travelTag = "travel"

    var isTravel: Bool {
        get { tags.contains(Product.travelTag) }
        set {
            if newValue, !tags.contains(Product.travelTag) { tags.append(Product.travelTag) }
            if !newValue { tags.removeAll { $0 == Product.travelTag } }
        }
    }

    var usedToday: Bool {
        guard let lastUsedAt else { return false }
        _ = DayClock.shared.today
        return Calendar.current.isDateInToday(lastUsedAt)
    }

    /// Цвет подложки под фото, постоянный для средства.
    var tint: BloomTint { BloomTint.stable(for: name + brand) }
}

/// Скрывает нижнюю панель, пока открыта карточка средства: у карточки своя нижняя кнопка (BUG-04).
@MainActor
final class TabBarVisibility: ObservableObject {
    static let shared = TabBarVisibility()
    @Published private(set) var hiddenCount = 0
    /// S6: пока открыта клавиатура, панель вкладок не поднимается над ней, а прячется.
    @Published private(set) var keyboardShown = false
    var isHidden: Bool { hiddenCount > 0 || keyboardShown }
    /// Без клавиатуры: системную панель клавиатура закрывает сама.
    var isHiddenByScreen: Bool { hiddenCount > 0 }
    func hide() { hiddenCount += 1 }
    func show() { hiddenCount = max(hiddenCount - 1, 0) }

    private var observers: [NSObjectProtocol] = []
    private init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keyboardShown = true }
        })
        observers.append(center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keyboardShown = false }
        })
    }
}

/// S5: системный свайп назад от края работает и там, где своя кнопка «‹» вместо навигационной панели.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer == interactivePopGestureRecognizer else { return true }
        return viewControllers.count > 1
    }
}

extension View {
    /// Пока экран на виду, нижняя панель вкладок спрятана.
    func hidesBloomTabBar() -> some View {
        onAppear { TabBarVisibility.shared.hide() }
            .onDisappear { TabBarVisibility.shared.show() }
    }
}

// MARK: - Клавиатура: всегда есть «Готово»

extension View {
    /// «Готово» над клавиатурой: у цифровых и многострочных полей нет клавиши «Готово»,
    /// а у остальных она не всем очевидна. Ставится один раз на экран (иначе кнопки задвоятся).
    func keyboardDoneBar() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                } label: {
                    Text("Готово").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                }
            }
        }
    }
}
