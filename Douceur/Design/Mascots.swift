import SwiftUI

// Персонажи Douceur: мягкие фигурки (цветок, сердце, подушка, капля, облачко)
// в шейдерных переходах цвета, с простыми личиками. Рисуются кодом.

enum BlobShape: CaseIterable {
    case flower, heart, pillow, drop, cloud
}

enum BlobPalette: CaseIterable {
    /// персик → розовый (как «Угловой свет»)
    case peach
    /// розовый → малиновый
    case pink
    /// сиреневый → фиолетовый (как «Два пятна»)
    case violet
    /// голубой → лиловый
    case sky
    /// мятный → лаймовый
    case mint

    var colors: [Color] {
        switch self {
        case .peach: [Color(hex: 0xFFD3A6), Color(hex: 0xFFAE86), Color(hex: 0xFF8FA0)]
        case .pink: [Color(hex: 0xFFB3D6), Color(hex: 0xFF77B4), Color(hex: 0xE45AB0)]
        case .violet: [Color(hex: 0xE6A4FF), Color(hex: 0xC175F2), Color(hex: 0x9E5BEA)]
        case .sky: [Color(hex: 0xBFE0FF), Color(hex: 0x9CB8FF), Color(hex: 0xB792FF)]
        case .mint: [Color(hex: 0xD9FBB0), Color(hex: 0xA8EDB8), Color(hex: 0x7FD9B4)]
        }
    }

    var ink: Color {
        switch self {
        case .peach: Color(hex: 0x7A3A2A)
        case .pink: Color(hex: 0x6E1F4A)
        case .violet: Color(hex: 0x3F1C6B)
        case .sky: Color(hex: 0x2A3570)
        case .mint: Color(hex: 0x1F5A45)
        }
    }
}

enum BlobFace {
    /// закрытые глаза-дужки и улыбка
    case happy
    /// глаза-точки и улыбка
    case smile
    /// сонный: прикрытые глаза
    case sleepy
    /// удивлённый: точки и «о»
    case surprised
    /// подмигивает
    case wink
}

struct BlobCharacter: View {
    var shape: BlobShape = .flower
    var palette: BlobPalette = .pink
    var face: BlobFace = .happy
    var size: CGFloat = 64
    /// Лёгкое покачивание (уважает «Уменьшение движения»).
    var floats = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        ZStack {
            body(shape)
                .fill(LinearGradient(colors: palette.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            // мягкий объём: светлое пятно сверху слева и тень снизу справа
            body(shape)
                .fill(RadialGradient(colors: [.white.opacity(0.55), .clear], center: UnitPoint(x: 0.3, y: 0.22),
                                     startRadius: 0, endRadius: size * 0.55))
            body(shape)
                .fill(RadialGradient(colors: [.clear, palette.colors.last!.opacity(0.35)], center: UnitPoint(x: 0.35, y: 0.3),
                                     startRadius: size * 0.35, endRadius: size * 0.8))
            FaceView(face: face, ink: palette.ink, size: size)
                .offset(y: faceOffset)
        }
        .frame(width: size, height: size)
        .drawingGroup()
        .shadow(color: palette.colors.last!.opacity(0.25), radius: size * 0.12, y: size * 0.08)
        .offset(y: floats && !reduceMotion && up ? -size * 0.05 : 0)
        .onAppear {
            guard floats, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { up = true }
        }
        .accessibilityHidden(true)
    }

    private var faceOffset: CGFloat {
        switch shape {
        case .heart: -size * 0.06
        case .drop: size * 0.12
        case .cloud: size * 0.04
        default: 0
        }
    }

    private func body(_ s: BlobShape) -> AnyShape {
        switch s {
        case .flower: AnyShape(FlowerShape())
        case .heart: AnyShape(SoftHeartShape())
        case .pillow: AnyShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).inset(by: size * 0.08))
        case .drop: AnyShape(DropShape())
        case .cloud: AnyShape(CloudShape())
        }
    }
}

private struct FaceView: View {
    var face: BlobFace
    var ink: Color
    var size: CGFloat

    var body: some View {
        Canvas { ctx, sz in
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            let eyeDX = sz.width * 0.13, eyeY = c.y - sz.height * 0.04
            let lw = max(1.2, sz.width * 0.035)
            let style = StrokeStyle(lineWidth: lw, lineCap: .round)
            func dot(_ x: CGFloat) {
                let r = sz.width * 0.045
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: eyeY - r * 1.2, width: r * 2, height: r * 2.4)), with: .color(ink))
            }
            func arcEye(_ x: CGFloat, down: Bool) {
                var p = Path()
                let w = sz.width * 0.07
                p.move(to: CGPoint(x: x - w, y: eyeY))
                p.addQuadCurve(to: CGPoint(x: x + w, y: eyeY), control: CGPoint(x: x, y: eyeY + (down ? w : -w)))
                ctx.stroke(p, with: .color(ink), style: style)
            }
            func line(_ x: CGFloat) {
                var p = Path()
                p.move(to: CGPoint(x: x - sz.width * 0.06, y: eyeY)); p.addLine(to: CGPoint(x: x + sz.width * 0.06, y: eyeY))
                ctx.stroke(p, with: .color(ink), style: style)
            }
            switch face {
            case .happy: arcEye(c.x - eyeDX, down: false); arcEye(c.x + eyeDX, down: false)
            case .smile, .surprised: dot(c.x - eyeDX); dot(c.x + eyeDX)
            case .sleepy: line(c.x - eyeDX); line(c.x + eyeDX)
            case .wink: dot(c.x - eyeDX); arcEye(c.x + eyeDX, down: false)
            }
            // рот
            let mouthY = eyeY + sz.height * 0.12
            if face == .surprised {
                let r = sz.width * 0.04
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: mouthY - r, width: r * 2, height: r * 2.2)), with: .color(ink), style: style)
            } else {
                var m = Path()
                let w = sz.width * (face == .sleepy ? 0.06 : 0.09)
                m.move(to: CGPoint(x: c.x - w, y: mouthY))
                m.addQuadCurve(to: CGPoint(x: c.x + w, y: mouthY), control: CGPoint(x: c.x, y: mouthY + w * 0.9))
                ctx.stroke(m, with: .color(ink), style: style)
            }
            // румянец
            if face == .happy || face == .smile || face == .wink {
                let r = sz.width * 0.05
                for x in [c.x - eyeDX * 1.75, c.x + eyeDX * 1.75] {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: mouthY - r * 0.9, width: r * 2, height: r * 1.3)),
                             with: .color(.white.opacity(0.35)))
                }
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Формы

struct FlowerShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let R = min(rect.width, rect.height) / 2
        let petal = R * 0.42, dist = R * 0.5
        for i in 0..<5 {
            let a = Double(i) * 2 * .pi / 5 - .pi / 2
            let pc = CGPoint(x: c.x + CGFloat(cos(a)) * dist, y: c.y + CGFloat(sin(a)) * dist)
            p.addEllipse(in: CGRect(x: pc.x - petal, y: pc.y - petal, width: petal * 2, height: petal * 2))
        }
        p.addEllipse(in: CGRect(x: c.x - dist, y: c.y - dist, width: dist * 2, height: dist * 2))
        return p
    }
}

struct SoftHeartShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.9))
        p.addCurve(to: CGPoint(x: w * 0.06, y: h * 0.4), control1: CGPoint(x: w * 0.3, y: h * 0.8), control2: CGPoint(x: w * 0.06, y: h * 0.62))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.22), control1: CGPoint(x: w * 0.06, y: h * 0.12), control2: CGPoint(x: w * 0.4, y: h * 0.08))
        p.addCurve(to: CGPoint(x: w * 0.94, y: h * 0.4), control1: CGPoint(x: w * 0.6, y: h * 0.08), control2: CGPoint(x: w * 0.94, y: h * 0.12))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.9), control1: CGPoint(x: w * 0.94, y: h * 0.62), control2: CGPoint(x: w * 0.7, y: h * 0.8))
        p.closeSubpath()
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

struct DropShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.06))
        p.addCurve(to: CGPoint(x: w * 0.88, y: h * 0.62), control1: CGPoint(x: w * 0.62, y: h * 0.24), control2: CGPoint(x: w * 0.88, y: h * 0.4))
        p.addCurve(to: CGPoint(x: w * 0.12, y: h * 0.62), control1: CGPoint(x: w * 0.88, y: h * 1.02), control2: CGPoint(x: w * 0.12, y: h * 1.02))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.06), control1: CGPoint(x: w * 0.12, y: h * 0.4), control2: CGPoint(x: w * 0.38, y: h * 0.24))
        p.closeSubpath()
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        let circles: [(CGFloat, CGFloat, CGFloat)] = [(0.3, 0.55, 0.24), (0.5, 0.42, 0.3), (0.72, 0.55, 0.24), (0.5, 0.62, 0.26)]
        for (x, y, r) in circles {
            p.addEllipse(in: CGRect(x: rect.minX + w * (x - r), y: rect.minY + h * (y - r), width: w * r * 2, height: h * r * 2))
        }
        return p
    }
}

// MARK: - Персонаж: переливающийся лавандовый шар

/// Мягкий «моти»: купол сверху, чуть приплюснутый низ.
struct MochiShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h * 0.6))
        p.addCurve(to: CGPoint(x: w * 0.5, y: 0), control1: CGPoint(x: 0, y: h * 0.16), control2: CGPoint(x: w * 0.2, y: 0))
        p.addCurve(to: CGPoint(x: w, y: h * 0.6), control1: CGPoint(x: w * 0.8, y: 0), control2: CGPoint(x: w, y: h * 0.16))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h), control1: CGPoint(x: w, y: h * 0.9), control2: CGPoint(x: w * 0.8, y: h))
        p.addCurve(to: CGPoint(x: 0, y: h * 0.6), control1: CGPoint(x: w * 0.2, y: h), control2: CGPoint(x: 0, y: h * 0.9))
        p.closeSubpath()
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// Тело шара: лавандовая основа, внутри медленно переливаются розовый, персик и фиолетовый.
/// r38: поверх — объём: тёмный тон у самого низа, мягкий блик слева сверху, точка-блик и светлый ободок по краю.
private struct OrbShell: View {
    var size: CGFloat
    var swirl: Bool

    var body: some View {
        let h = size * 0.82
        // На маленьком Спуне (44 pt на Главной) ободок и точка мельче пикселя: держим минимум и приглушаем.
        let small = size < 60
        ZStack {
            MochiShape().fill(LinearGradient(colors: [Color(hex: 0xD9CCFF), Color(hex: 0xBBA4FF)],
                                              startPoint: .top, endPoint: .bottom))
            ZStack {
                blob(Color(hex: 0xFF9CCB), x: -0.22, y: 0.18, r: 0.42)
                blob(Color(hex: 0xFFC49E), x: 0.24, y: 0.26, r: 0.36)
                blob(Color(hex: 0x8C6BFF), x: 0.26, y: -0.2, r: 0.38)
                blob(Color(hex: 0xF3D9FF), x: -0.2, y: -0.24, r: 0.34)
            }
            .rotationEffect(.degrees(swirl ? 360 : 0))
            .blur(radius: size * 0.1)
            .frame(width: size, height: h)
            .clipShape(MochiShape())
            MochiShape().fill(RadialGradient(colors: [.white.opacity(0.4), .white.opacity(0)],
                                             center: UnitPoint(x: 0.5, y: 0.62), startRadius: 0, endRadius: size * 0.4))
            // r38: детали объёма, всё внутри формы.
            ZStack {
                // тёмный фиолетовый тон у самого низа
                Ellipse().fill(Color(hex: 0x7253D8).opacity(0.28))
                    .frame(width: size, height: h * 0.4)
                    .blur(radius: size * 0.03)
                    .position(x: size * 0.5, y: h * 1.02)
                // мягкий блик слева сверху
                Ellipse().fill(Color.white.opacity(0.7))
                    .frame(width: size * 0.34, height: size * 0.14)
                    .rotationEffect(.degrees(-24))
                    .blur(radius: size * 0.03)
                    .position(x: size * 0.3, y: h * 0.2)
                // точка-блик слева
                Circle().fill(Color.white.opacity(small ? 0.6 : 0.75))
                    .frame(width: max(2.2, size * 0.05), height: max(2.2, size * 0.05))
                    .position(x: size * 0.16, y: h * 0.4)
                // тонкий светлый ободок: половина линии срезается краем формы
                MochiShape().stroke(Color.white.opacity(small ? 0.4 : 0.55), lineWidth: max(1.2, size * 0.02))
            }
            .frame(width: size, height: h)
            .clipShape(MochiShape())
        }
        .frame(width: size, height: h)
    }

    private func blob(_ color: Color, x: CGFloat, y: CGFloat, r: CGFloat) -> some View {
        Circle().fill(color.opacity(0.85))
            .frame(width: size * r * 2, height: size * r * 2)
            .offset(x: size * x, y: size * y)
    }
}

/// r38: мягкая тень-эллипс на «полу» под Спуном. Кладётся под тело снаружи его движений,
/// чтобы в прыжке тень оставалась на месте; `lift` 0…1 — насколько Спун оторвался от пола.
private struct OrbGroundShadow: View {
    var size: CGFloat
    var lift: CGFloat = 0
    /// Спун на подушке: тень шире и ниже, под подушкой.
    var underPillow = false

    var body: some View {
        let h = size * 0.82
        let fade: Double = 0.16 * (1.0 - 0.35 * Double(lift))
        Ellipse().fill(Color(hex: 0x6B4FD0).opacity(fade))
            .frame(width: size * (underPillow ? 1.12 : 0.68), height: h * 0.12)
            .blur(radius: size * 0.03)
            .scaleEffect(1 - 0.18 * lift)
            // центр эллипса на 1,03 высоты тела, как в макете (под подушкой ниже)
            .offset(y: h * (underPillow ? 0.16 : 0.09))
            .allowsHitTesting(false)
    }
}

/// Лавандовый шар в цветах иконки, спит. Для пустых мест, где ещё ничего нет.
/// Дышит (scale), если не включено «Уменьшение движения».
struct TravelOrb: View {
    var size: CGFloat = 76
    var animated = true
    /// Лицо: по умолчанию спит; в аватаре — улыбается (.day).
    var face: OrbMood = .night

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false
    @State private var swirl = false

    private var moving: Bool { animated && !reduceMotion }

    var body: some View {
        let h = size * 0.82
        ZStack {
            OrbShell(size: size, swirl: swirl)
            OrbFace(emotion: SpoonEmotion(mood: face), size: size, t: 0)
                .frame(width: size, height: h)
        }
        .frame(width: size, height: h)
        // r38: прежнее свечение под телом убрано: вместе с тенью-эллипсом низ выглядел тяжело.
        .compositingGroup()
        .scaleEffect(moving && breathe ? 1.035 : 1, anchor: .bottom)
        .background(alignment: .bottom) { OrbGroundShadow(size: size) }
        .onAppear {
            guard moving else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { breathe = true }
            withAnimation(.linear(duration: 16).repeatForever(autoreverses: false)) { swirl = true }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Настроение по времени суток

enum OrbMood: String, CaseIterable {
    case morning, day, evening, night

    /// Утро 5–11, день 11–17, вечер 17–22, ночь 22–5 по местному времени телефона.
    static func current(date: Date = .now, calendar: Calendar = .current) -> OrbMood {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-mood"), i + 1 < args.count, let forced = OrbMood(rawValue: args[i + 1]) {
            return forced
        }
        var cal = calendar
        cal.timeZone = .current
        switch cal.component(.hour, from: date) {
        case 5..<11: return .morning
        case 11..<17: return .day
        case 17..<22: return .evening
        default: return .night
        }
    }

    /// Пожелания Спуна (сборка 23, согласованы, spoon-wishes.md): на «ты», Спун мужского рода, пользователь
    /// без рода, без длинных тире; эмодзи можно (только у Спуна) — перед ними неразрывный пробел, чтобы
    /// эмодзи переносилось вместе со словом. По 8 на часть суток, одно в день, по кругу.
    var wishes: [String] {
        switch self {
        case .morning: [L("Рад тебя видеть! Надеюсь, тебе снилось что-то хорошее 💜"),
                        L("Я тут всю ночь полку сторожил, всё на месте!"),
                        L("Стакан воды до кофе, а? Коже будет приятно"),
                        L("Проснулся раньше тебя и уже соскучился 🥰"),
                        L("Не торопись сегодня. Красивое утро не любит спешки"),
                        L("SPF не забудь, даже если за окном пасмурно. Я проверю!"),
                        L("Ура, новый день! Я уже на месте"),
                        L("Сегодня точно будет хороший день, я чувствую ☀️")]
        case .day: [L("Не забывай отдыхать между делами, кожа от стресса тускнеет!"),
                    L("Сделай пару глотков воды. Кожа скажет спасибо, а я порадуюсь 💧"),
                    L("Улыбнись хоть разок, тебе идёт"),
                    L("Я тут посчитал баночки. Все на месте, никто не сбежал"),
                    L("Если день тяжёлый, вечером устроим себе спа. Договорились? 🫶"),
                    L("Посмотри в окно минутку. Глазам тоже нужен отдых"),
                    L("Ты сегодня молодец. Просто так, напоминаю 🤍"),
                    L("Руки помыть, крем нанести, плечи расслабить. Вот, уже лучше")]
        case .evening: [L("Давай сделаем масочки перед сном? 🧖"),
                        L("Пора смыть день. Всё лишнее пусть уходит вместе с пенкой"),
                        L("Вечер без спешки, это лучший вечер"),
                        L("Я уже зеваю, а ты как?"),
                        L("Крем, бальзам для губ и спать. План идеальный"),
                        L("Сегодня было много всего. Можно выдохнуть"),
                        L("Включим что-нибудь уютное и нанесём что-нибудь приятное?"),
                        L("Полка готова ко сну. А ты? 🌙")]
        case .night: [L("Я останусь тут на полке, спать не буду, буду следить!"),
                      L("Хр-р… Я не сплю. Просто глаза отдыхают"),
                      L("Сладких снов. Полку я посторожу 💤"),
                      L("Хороший сон лучше любой сыворотки, честно 💜"),
                      L("Шшш, баночки уже спят. И тебе пора"),
                      L("Если не спится, я тоже тут. Но лучше спи"),
                      L("Завтра будет новый день и новый уход. А сейчас подушка"),
                      L("Тихо-тихо. Только ночной крем не забудь…")]
        }
    }

    /// Пожелание на сегодня: одно и то же весь день, завтра — следующее. `-wish-index N` — для снимков.
    func wish(on date: Date = .now) -> String {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-wish-index"), i + 1 < args.count, let n = Int(args[i + 1]) {
            return wishes[abs(n) % wishes.count]
        }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return wishes[day % wishes.count]
    }

    var greeting: String {
        switch self {
        case .morning: L("Доброе утро")
        case .day: L("Добрый день")
        case .evening: L("Добрый вечер")
        case .night: L("Доброй ночи")
        }
    }
}

// MARK: - Эмоции Спуна (r38)

/// Десять настроений Спуна. Первые пять были раньше (время суток и просрочка), остальные добавлены в r38.
/// Имена совпадают со значениями аргумента запуска `-spoon`.
enum SpoonEmotion: String, CaseIterable {
    /// радость (день)
    case joy
    /// восторг: глаза-звёздочки, искры
    case wow
    /// уютно (вечер)
    case cozy
    /// спит (ночь)
    case sleep
    /// зевает (утро)
    case yawn
    /// грустит (на полке просрочка)
    case sad
    /// волнуется (срок скоро истекает)
    case worry
    /// удивлён
    case oh
    /// подмигивает
    case wink
    /// влюблён
    case love

    /// Настроение по времени суток и просрочке, как было до r38.
    init(mood: OrbMood, isSad: Bool = false) {
        if isSad { self = .sad; return }
        switch mood {
        case .morning: self = .yawn
        case .day: self = .joy
        case .evening: self = .cozy
        case .night: self = .sleep
        }
    }

    /// Только для снимков: `-spoon joy|wow|cozy|sleep|yawn|sad|worry|oh|wink|love` — эмоция Спуна на Главной.
    static var forced: SpoonEmotion? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-spoon"), i + 1 < args.count else { return nil }
        return SpoonEmotion(rawValue: args[i + 1])
    }

    /// Только для снимков: с `-spoon-live` принудительная эмоция и галерея двигаются; без него стоят в позе из макета.
    static var forcedIsLive: Bool { ProcessInfo.processInfo.arguments.contains("-spoon-live") }

    /// Подпись в галерее.
    var title: String {
        switch self {
        case .joy: L("Радость")
        case .wow: L("Восторг")
        case .cozy: L("Уютно")
        case .sleep: L("Спит")
        case .yawn: L("Зевает")
        case .sad: L("Грустит")
        case .worry: L("Волнуется")
        case .oh: L("Удивлён")
        case .wink: L("Подмигивает")
        case .love: L("Влюблён")
        }
    }

    var accessibilityText: String {
        switch self {
        case .joy: L("Спун улыбается")
        case .wow: L("Спун в восторге")
        case .cozy: L("Спун отдыхает")
        case .sleep: L("Спун спит")
        case .yawn: L("Спун просыпается")
        case .sad: L("Спун грустит: на полке есть просроченное")
        case .worry: L("Спун волнуется: срок скоро истекает")
        case .oh: L("Спун удивлён")
        case .wink: L("Спун подмигивает")
        case .love: L("Спун влюблён")
        }
    }

    /// Есть ли значки рядом со Спуном (искры, «!», сердечки).
    fileprivate var hasExtras: Bool {
        switch self {
        case .wow, .oh, .wink, .love: true
        default: false
        }
    }
}

/// Тот же шар, но живой — рядом с приветствием на Главной.
/// Утро: щурится, зевает и потягивается. День: улыбается, подпрыгивает, моргает.
/// Вечер: сидит, довольная полуулыбка, румянец, медленно покачивается. Ночь: спит, «z», дышит.
/// r38: ещё пять эмоций через `emotion` (восторг, волнуется, удивлён, подмигивает, влюблён).
/// Рук нет — всё глазами, ртом, румянцем и формой тела. С «Уменьшением движения» — статичная поза.
struct MoodOrb: View {
    var mood: OrbMood
    var size: CGFloat = 52
    /// r9: на полке есть просрочка — Спун грустит (глаза-капельки вниз, маленький ротик-скобка, слезинка).
    var isSad = false
    /// r38: явная эмоция. Если задана, перекрывает и время суток, и `isSad`.
    var emotion: SpoonEmotion? = nil
    /// Статичная поза без движения (для снимков), как при «Уменьшении движения».
    var still = false
    /// r38: предмет рядом со Спуном. nil — автоматически по дню (`SpoonProp.automatic`), `.none` — без предмета.
    /// Предмет от другого настроения не показывается.
    var prop: SpoonProp? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var start = Date.now

    private var shown: SpoonEmotion { emotion ?? SpoonEmotion(mood: mood, isSad: isSad) }
    private var frozen: Bool { reduceMotion || still }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: frozen)) { context in
            let t = frozen ? 0 : context.date.timeIntervalSince(start)
            orb(t: t)
        }
        .frame(width: size * 1.3, height: size * 1.15)
        .accessibilityElement()
        .accessibilityLabel(shown.accessibilityText)
    }

    /// Предмет для показа: явный (если подходит к настроению) или автоматический по дню.
    private func shownProp(for e: SpoonEmotion) -> SpoonProp {
        guard let prop else { return SpoonProp.automatic(for: e) }
        return prop.emotion == e ? prop : .none
    }

    private func propLayer(_ p: SpoonProp, _ layer: SpoonPropLayer, _ t: Double) -> some View {
        SpoonPropCanvas(prop: p, layer: layer, size: size, t: t, dim: scheme == .dark)
            .frame(width: size * 1.3, height: size * 1.15)
    }

    private func orb(t: Double) -> some View {
        let h = size * 0.82
        let e = shown
        let m = motion(t: t, emotion: e)
        let p = shownProp(for: e)
        return ZStack {
            OrbShell(size: size, swirl: false)
                .hueRotation(.degrees(sin(t * 2 * .pi / 9) * 6))
            if p == .sheetMask { propLayer(p, .skin, t) }
            OrbFace(emotion: e, size: size, t: t)
                .frame(width: size, height: h)
            if p == .eyeMask || p == .towel { propLayer(p, .wear, t) }
        }
        .frame(width: size, height: h)
        // r38: прежнее свечение под телом убрано: вместе с тенью-эллипсом низ выглядел тяжело.
        .compositingGroup()
        .scaleEffect(x: m.sx, y: m.sy, anchor: .bottom)
        .rotationEffect(.degrees(m.tilt), anchor: .bottom)
        .offset(x: m.dx, y: m.dy)
        .background { if p == .pillow { propLayer(p, .back, t) } }
        .background(alignment: .bottom) {
            OrbGroundShadow(size: size, lift: min(1, max(0, -m.dy / (size * 0.09))), underPillow: p == .pillow)
        }
        .overlay { if p == .pillow || p == .hourglass { propLayer(p, .front, t) } }
        .overlay(alignment: .topTrailing) {
            if e == .sleep { SleepZ(size: size, t: t, still: frozen) }
        }
        .overlay {
            if e.hasExtras {
                SpoonExtras(emotion: e, size: size, t: t)
                    .frame(width: size * 1.3, height: size * 1.15)
            }
        }
    }

    private struct Motion { var sx: CGFloat = 1, sy: CGFloat = 1, tilt: Double = 0, dx: CGFloat = 0, dy: CGFloat = 0 }

    private func motion(t: Double, emotion: SpoonEmotion) -> Motion {
        var m = Motion()
        switch emotion {
        case .sad:
            // медленно «вздыхает»: чуть оседает и покачивается
            let b = sin(t * 2 * .pi / 4.6)
            m.sy = 1 - 0.035 * CGFloat(max(0, b))
            m.sx = 1 + 0.02 * CGFloat(max(0, b))
            m.tilt = sin(t * 2 * .pi / 9) * 2.5
        case .yawn:
            // потягивание во время зевка: вытягивается вверх, сужается (в статичной позе тело не тянется)
            let y = t == 0 ? 0 : OrbFace.yawn(t)
            m.sy = 1 + 0.08 * y
            m.sx = 1 - 0.04 * y
            m.tilt = sin(t * 2 * .pi / 7) * 2 * (1 - y)
        case .joy:
            // лёгкое подпрыгивание со сжатием при приземлении
            let period = 1.8
            let phase = (t.truncatingRemainder(dividingBy: period)) / period
            let hop = max(0, sin(phase * 2 * .pi))            // 0…1…0 в первой половине
            let land = max(0, -sin(phase * 2 * .pi))           // вторая половина — на земле
            m.dy = -CGFloat(hop) * size * 0.09
            m.sy = 1 + 0.04 * CGFloat(hop) - 0.06 * CGFloat(pow(land, 3))
            m.sx = 1 - 0.02 * CGFloat(hop) + 0.05 * CGFloat(pow(land, 3))
        case .cozy:
            m.tilt = sin(t * 2 * .pi / 4.2) * 5
            m.sy = 1 + 0.012 * sin(t * 2 * .pi / 4.2 * 2)
        case .sleep:
            let b = sin(t * 2 * .pi / 3.4)
            m.sy = 1 + 0.03 * b
            m.sx = 1 - 0.01 * b
        case .wow:
            // быстрые маленькие прыжки: тот же рисунок, что днём, но втрое чаще и ниже
            let period = 0.62
            let phase = (t.truncatingRemainder(dividingBy: period)) / period
            let hop = max(0, sin(phase * 2 * .pi))
            let land = max(0, -sin(phase * 2 * .pi))
            m.dy = -CGFloat(hop) * size * 0.055
            m.sy = 1 + 0.03 * CGFloat(hop) - 0.05 * CGFloat(pow(land, 3))
            m.sx = 1 - 0.015 * CGFloat(hop) + 0.04 * CGFloat(pow(land, 3))
        case .worry:
            // мелкая дрожь влево-вправо, то сильнее, то слабее
            let amp = 0.55 + 0.45 * sin(t * 2 * .pi / 2.3)
            m.dx = CGFloat(sin(t * 2 * .pi / 0.2) * amp) * size * 0.012
            m.tilt = sin(t * 2 * .pi / 0.27) * 0.7 * amp
        case .oh:
            // резко вытягивается вверх и возвращается
            let p = OrbFace.pop(t)
            m.sy = 1 + 0.12 * p
            m.sx = 1 - 0.05 * p
        case .wink:
            // лёгкий наклон в сторону подмигивающего глаза; в статичной позе стоит ровно, как в макете
            if t != 0 { m.tilt = 4 * OrbFace.wink(t) + sin(t * 2 * .pi / 5) * 1.2 }
        case .love:
            // медленно покачивается и чуть «вздыхает»
            m.tilt = sin(t * 2 * .pi / 3.6) * 4
            m.sy = 1 + 0.015 * sin(t * 2 * .pi / 1.8)
        }
        return m
    }
}

extension MoodOrb {
    /// Спун с явной эмоцией, без привязки ко времени суток.
    init(emotion: SpoonEmotion, size: CGFloat = 52, still: Bool = false, prop: SpoonProp? = nil) {
        self.init(mood: .day, size: size, isSad: false, emotion: emotion, still: still, prop: prop)
    }
}

/// Значки, из которых собраны эмоции: искра, сердечко, капля.
private enum SpoonGlyph {
    /// Четырёхлучевая искра с вогнутыми сторонами. `rotation` в радианах.
    static func spark(at c: CGPoint, size s: CGFloat, rotation: Double = 0) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - s))
        p.addQuadCurve(to: CGPoint(x: c.x + s, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + s), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x - s, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - s), control: c)
        p.closeSubpath()
        guard rotation != 0 else { return p }
        return p.applying(CGAffineTransform(translationX: -c.x, y: -c.y)
            .concatenating(CGAffineTransform(rotationAngle: rotation))
            .concatenating(CGAffineTransform(translationX: c.x, y: c.y)))
    }

    static func heart(at c: CGPoint, size s: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y + s * 0.9))
        p.addCurve(to: CGPoint(x: c.x, y: c.y - s * 0.3),
                   control1: CGPoint(x: c.x - s * 1.4, y: c.y - s * 0.1), control2: CGPoint(x: c.x - s * 0.6, y: c.y - s))
        p.addCurve(to: CGPoint(x: c.x, y: c.y + s * 0.9),
                   control1: CGPoint(x: c.x + s * 0.6, y: c.y - s), control2: CGPoint(x: c.x + s * 1.4, y: c.y - s * 0.1))
        p.closeSubpath()
        return p
    }

    /// Капля остриём вверх; `s` — полуширина.
    static func drop(at c: CGPoint, size s: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - s * 1.5))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + s * 0.83), control: CGPoint(x: c.x + s, y: c.y))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - s * 1.5), control: CGPoint(x: c.x - s, y: c.y))
        p.closeSubpath()
        return p
    }
}

/// Личико шара под эмоцию. `t` — время анимации в секундах; `t == 0` — статичная поза из макета.
private struct OrbFace: View {
    var emotion: SpoonEmotion
    var size: CGFloat
    var t: Double

    /// Зевок: раз в 6 с, плавно 0 → 1 → 0 за ~1,6 с. В статичной позе рот раскрыт, как в макете.
    static func yawn(_ t: Double) -> Double {
        let period = 6.0
        let local = t.truncatingRemainder(dividingBy: period) - 3.6
        guard local > 0, local < 1.6 else { return t == 0 ? 0.8 : 0 }
        let x = local / 1.6
        return sin(x * .pi)
    }

    /// Удивление: раз в 3,4 с резкий рывок 0 → 1 (за 0,12 с) и плавный возврат (за 0,48 с).
    static func pop(_ t: Double) -> Double {
        let period = 3.4
        let local = t.truncatingRemainder(dividingBy: period) - 2.4
        guard local > 0, local < 0.6 else { return 0 }
        let x = local / 0.6
        if x < 0.2 { return sin(x / 0.2 * .pi / 2) }
        let back = cos((x - 0.2) / 0.8 * .pi / 2)
        return back * back
    }

    /// Подмигивание: цикл 3 с, начинается с закрытого глаза (поза из макета). 1 — закрыт, 0 — открыт.
    static func wink(_ t: Double) -> Double {
        let local = t.truncatingRemainder(dividingBy: 3.0)
        if local < 0.7 { return 1 }
        if local < 0.82 { return 1 - (local - 0.7) / 0.12 }
        if local < 2.88 { return 0 }
        return (local - 2.88) / 0.12
    }

    /// Моргание: раз в ~4 с глаза на 0,16 с закрываются.
    private func blink(_ t: Double) -> Double {
        let period = 4.2
        let local = t.truncatingRemainder(dividingBy: period)
        guard local > 3.9, local < 4.06 else { return 1 }
        let x = (local - 3.9) / 0.16
        return abs(cos(x * .pi)) * 0.9 + 0.1
    }

    var body: some View {
        Canvas { ctx, sz in
            let ink = Color(hex: 0x2E2233)
            let tongue = Color(hex: 0xFF8FB0)
            let still = t == 0
            let cx = sz.width / 2
            let eyeY = sz.height * 0.5, dx = sz.width * 0.17, w = sz.width * 0.065
            let lw = max(1.4, sz.width * 0.026)
            let style = StrokeStyle(lineWidth: lw, lineCap: .round)
            let mouthY = eyeY + sz.height * 0.15
            // r38: глаза чуть крупнее
            let eyeR = sz.width * 0.056

            func closedArc(_ x: CGFloat, down: Bool, depth: CGFloat = 1.2) {
                var p = Path()
                p.move(to: CGPoint(x: x - w, y: eyeY))
                p.addQuadCurve(to: CGPoint(x: x + w, y: eyeY), control: CGPoint(x: x, y: eyeY + (down ? w * depth : -w * depth)))
                ctx.stroke(p, with: .color(ink), style: style)
            }
            /// Открытый глаз с двумя бликами; `open` 0…1 — моргание.
            func openEye(_ x: CGFloat, open: Double, scale: CGFloat = 1) {
                let r = eyeR * scale
                let o = CGFloat(open)
                let hgt = r * 2.4 * o
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: eyeY - hgt / 2, width: r * 2, height: max(hgt, lw))), with: .color(ink))
                guard open > 0.55 else { return }
                let g = r * 0.36
                ctx.fill(Path(ellipseIn: CGRect(x: x - r * 0.3 - g, y: eyeY - r * 0.45 * o - g, width: g * 2, height: g * 2)),
                         with: .color(.white))
                let g2 = r * 0.16
                ctx.fill(Path(ellipseIn: CGRect(x: x + r * 0.35 - g2, y: eyeY + r * 0.4 * o - g2, width: g2 * 2, height: g2 * 2)),
                         with: .color(.white.opacity(0.8)))
            }
            func cheeks(_ alpha: Double, _ scale: CGFloat = 1) {
                var c = ctx
                c.addFilter(.blur(radius: 1.5))
                let cw = sz.width * 0.16 * scale, ch = sz.width * 0.095 * scale
                let top = eyeY + sz.height * 0.1
                for x in [cx - dx * 1.55, cx + dx * 1.55] {
                    c.fill(Path(ellipseIn: CGRect(x: x - cw / 2, y: top, width: cw, height: ch)),
                           with: .color(Color(hex: 0xFF7FA8).opacity(alpha)))
                }
                // r38: по два коротких штриха на румянце. На совсем маленьком Спуне их не видно — не рисуем.
                guard sz.width >= 36 else { return }
                let u = sz.width
                var strokes = Path()
                for x in [cx - dx * 1.55, cx + dx * 1.55] {
                    for sx in [x - u * 0.02, x + u * 0.0133] {
                        strokes.move(to: CGPoint(x: sx, y: top + ch * 0.3))
                        strokes.addLine(to: CGPoint(x: sx - u * 0.0133, y: top + ch * 0.3 + u * 0.0267))
                    }
                }
                ctx.stroke(strokes, with: .color(Color(hex: 0xF0558A).opacity(0.45)),
                           style: StrokeStyle(lineWidth: max(0.7, u * 0.0073), lineCap: .round))
            }
            func smile(width: CGFloat, depth: CGFloat, offsetX: CGFloat = 0, tilt: CGFloat = 0) {
                var m = Path()
                m.move(to: CGPoint(x: cx - width + offsetX, y: mouthY + tilt))
                m.addQuadCurve(to: CGPoint(x: cx + width + offsetX, y: mouthY - tilt),
                               control: CGPoint(x: cx + offsetX, y: mouthY + depth))
                ctx.stroke(m, with: .color(ink), style: style)
            }
            /// Бровь над глазом: внешний край ниже на `drop`, внутренний выше на `rise`.
            func brow(_ x: CGFloat, dir: CGFloat, outer: CGFloat, inner: CGFloat, drop: CGFloat, rise: CGFloat) {
                var p = Path()
                let by = eyeY - sz.width * 0.1
                p.move(to: CGPoint(x: x - outer * dir, y: by + drop))
                p.addLine(to: CGPoint(x: x + inner * dir, y: by - rise))
                ctx.stroke(p, with: .color(ink.opacity(0.8)), style: StrokeStyle(lineWidth: lw * 0.85, lineCap: .round))
            }

            switch emotion {
            case .sad:
                // Глаза открыты, но поменьше; над ними — бровки «домиком».
                let b = blink(t)
                openEye(cx - dx, open: b, scale: 0.85); openEye(cx + dx, open: b, scale: 0.85)
                for (x, dir) in [(cx - dx, CGFloat(1)), (cx + dx, CGFloat(-1))] {
                    brow(x, dir: dir, outer: w * 1.1, inner: w * 0.9, drop: w * 0.55, rise: w * 0.15)
                }
                cheeks(0.35)
                // ротик-скобка вниз
                var m = Path()
                let mw = sz.width * 0.065
                m.move(to: CGPoint(x: cx - mw, y: mouthY + w * 0.7))
                m.addQuadCurve(to: CGPoint(x: cx + mw, y: mouthY + w * 0.7), control: CGPoint(x: cx, y: mouthY - w * 0.5))
                ctx.stroke(m, with: .color(ink), style: style)
                // слезинка под правым глазом: медленно набегает и тает
                let cycle = (t / 3.2).truncatingRemainder(dividingBy: 1)
                let fall = still ? 0.45 : cycle
                let tr = sz.width * 0.03
                let tx = cx + dx + w * 0.2, ty = eyeY + sz.width * 0.07 + CGFloat(fall) * sz.width * 0.08
                var tear = Path()
                tear.move(to: CGPoint(x: tx, y: ty - tr * 1.7))
                tear.addQuadCurve(to: CGPoint(x: tx + tr, y: ty), control: CGPoint(x: tx + tr * 0.9, y: ty - tr * 0.9))
                tear.addArc(center: CGPoint(x: tx, y: ty), radius: tr, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                tear.addQuadCurve(to: CGPoint(x: tx, y: ty - tr * 1.7), control: CGPoint(x: tx - tr * 0.9, y: ty - tr * 0.9))
                ctx.fill(tear, with: .color(Color(hex: 0x8FB6FF).opacity(0.95 * (1 - max(0, fall - 0.7) / 0.3))))
            case .sleep:
                closedArc(cx - dx, down: true); closedArc(cx + dx, down: true)
                cheeks(0.55)
                // r38: маленький приоткрытый ротик
                let rx = sz.width * 0.02, ry = sz.width * 0.016
                ctx.fill(Path(ellipseIn: CGRect(x: cx + sz.width * 0.02 - rx, y: mouthY + sz.width * 0.013 - ry, width: rx * 2, height: ry * 2)),
                         with: .color(ink.opacity(0.8)))
            case .yawn:
                let y = OrbFace.yawn(t)
                // прищур: короткие почти плоские дуги, во время зевка зажмуривается сильнее
                for x in [cx - dx, cx + dx] {
                    var p = Path()
                    let ww = w * (1 - 0.15 * CGFloat(y))
                    p.move(to: CGPoint(x: x - ww, y: eyeY - w * 0.1))
                    p.addQuadCurve(to: CGPoint(x: x + ww, y: eyeY - w * 0.1),
                                   control: CGPoint(x: x, y: eyeY + w * (0.35 + 0.6 * CGFloat(y))))
                    ctx.stroke(p, with: .color(ink), style: style)
                }
                cheeks(0.4)
                // маленький овальный рот, во время зевка раскрывается
                let mw = sz.width * (0.045 + 0.03 * CGFloat(y))
                let mh = sz.width * (0.03 + 0.09 * CGFloat(y))
                let mouth = Path(ellipseIn: CGRect(x: cx - mw, y: mouthY - mh * 0.4, width: mw * 2, height: mh))
                ctx.fill(mouth, with: .color(ink.opacity(0.85)))
                // r38: язычок в глубине рта и слезинка у глаза — только пока рот раскрыт
                let show = min(1, max(0, (y - 0.3) / 0.3))
                if show > 0 {
                    var inner = ctx
                    inner.clip(to: mouth)
                    let tw = mw * 0.62, th = mh * 0.28
                    inner.fill(Path(ellipseIn: CGRect(x: cx - tw, y: mouthY + mh * 0.6 - th * 1.7, width: tw * 2, height: th * 2)),
                               with: .color(tongue.opacity(show)))
                    let tr = max(1, sz.width * 0.017)
                    ctx.fill(Path(ellipseIn: CGRect(x: cx + dx + sz.width * 0.09 - tr, y: eyeY + sz.width * 0.013 - tr, width: tr * 2, height: tr * 2)),
                             with: .color(Color(hex: 0x8FB6FF).opacity(show)))
                }
            case .joy:
                let b = blink(t)
                openEye(cx - dx, open: b); openEye(cx + dx, open: b)
                cheeks(0.5)
                smile(width: sz.width * 0.1, depth: sz.width * 0.1)
            case .cozy:
                // довольные глаза-дуги вверх («^^»), полуулыбка, румянец ярче
                closedArc(cx - dx, down: false, depth: 0.9); closedArc(cx + dx, down: false, depth: 0.9)
                cheeks(0.75, 1.1)
                smile(width: sz.width * 0.075, depth: sz.width * 0.06, offsetX: sz.width * 0.015, tilt: sz.width * 0.012)
            case .wow:
                // глаза-звёздочки слегка пульсируют в такт прыжкам
                let pulse = 1 + 0.1 * CGFloat(sin(t * 2 * .pi / 0.62))
                for x in [cx - dx, cx + dx] {
                    ctx.fill(SpoonGlyph.spark(at: CGPoint(x: x, y: eyeY), size: eyeR * 1.7 * pulse), with: .color(ink))
                }
                cheeks(0.7, 1.1)
                // открытый рот с язычком
                let wd = sz.width * 0.09, dp = sz.width * 0.06
                var m = Path()
                m.move(to: CGPoint(x: cx - wd, y: mouthY))
                m.addQuadCurve(to: CGPoint(x: cx + wd, y: mouthY), control: CGPoint(x: cx, y: mouthY + dp * 2.2))
                m.closeSubpath()
                ctx.fill(m, with: .color(ink))
                ctx.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: lw * 0.5, lineCap: .round, lineJoin: .round))
                var inner = ctx
                inner.clip(to: m)
                inner.fill(Path(ellipseIn: CGRect(x: cx - wd * 0.45, y: mouthY + dp * 0.55, width: wd * 0.9, height: dp * 0.8)),
                           with: .color(tongue))
            case .worry:
                let b = blink(t)
                openEye(cx - dx, open: b, scale: 1.05); openEye(cx + dx, open: b, scale: 1.05)
                for (x, dir) in [(cx - dx, CGFloat(1)), (cx + dx, CGFloat(-1))] {
                    brow(x, dir: dir, outer: sz.width * 0.06, inner: sz.width * 0.06, drop: sz.width * 0.02, rise: 0)
                }
                cheeks(0.3)
                // волнистый рот: три полуволны, слегка «дышит»
                let seg = sz.width * 0.0533
                let amp = sz.width * 0.04 * (1 + 0.2 * CGFloat(sin(t * 2 * .pi / 0.9)))
                let y0 = mouthY + sz.width * 0.02
                var m = Path()
                m.move(to: CGPoint(x: cx - seg * 1.5, y: y0))
                for i in 0..<3 {
                    let x0 = cx - seg * 1.5 + seg * CGFloat(i)
                    m.addQuadCurve(to: CGPoint(x: x0 + seg, y: y0),
                                   control: CGPoint(x: x0 + seg / 2, y: y0 + (i % 2 == 0 ? -amp : amp)))
                }
                ctx.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
                // голубая капля у макушки: медленно сползает по краю, тает и появляется снова
                let p = still ? 0 : (t / 3.6).truncatingRemainder(dividingBy: 1)
                let alpha = still ? 1 : min(1, p / 0.12) * (1 - max(0, p - 0.72) / 0.28)
                let c = CGPoint(x: sz.width * (0.86 + 0.06 * CGFloat(p)), y: sz.height * (0.2 + 0.16 * CGFloat(p)))
                let drop = SpoonGlyph.drop(at: c, size: max(1.6, sz.width * 0.04))
                ctx.fill(drop, with: .color(Color(hex: 0x8FD3F0).opacity(alpha)))
                ctx.stroke(drop, with: .color(.white.opacity(0.7 * alpha)), lineWidth: max(0.6, sz.width * 0.0067))
            case .oh:
                // круглые белые глаза со зрачком; в момент рывка зрачки сужаются, рот раскрывается
                let b = CGFloat(blink(t)), p = CGFloat(OrbFace.pop(t))
                let rr = eyeR * 1.35, pr = eyeR * 0.6 * (1 - 0.25 * p)
                for x in [cx - dx, cx + dx] {
                    let eye = Path(ellipseIn: CGRect(x: x - rr, y: eyeY - rr * b, width: rr * 2, height: max(rr * 2 * b, lw)))
                    ctx.fill(eye, with: .color(.white))
                    ctx.stroke(eye, with: .color(ink), lineWidth: lw)
                    ctx.fill(Path(ellipseIn: CGRect(x: x - pr, y: eyeY - pr * b, width: pr * 2, height: pr * 2 * b)), with: .color(ink))
                }
                cheeks(0.4)
                let rx = sz.width * 0.035 * (1 + 0.25 * p), ry = sz.width * 0.045 * (1 + 0.35 * p)
                ctx.fill(Path(ellipseIn: CGRect(x: cx - rx, y: mouthY + sz.width * 0.03 - ry, width: rx * 2, height: ry * 2)),
                         with: .color(ink))
            case .wink:
                openEye(cx - dx, open: blink(t))
                // правый глаз: закрыт дугой, раз в 3 с открывается и снова подмигивает
                let k = OrbFace.wink(t)
                if k >= 0.5 {
                    closedArc(cx + dx, down: false, depth: 0.9 * CGFloat(0.4 + 0.6 * (k - 0.5) * 2))
                } else {
                    openEye(cx + dx, open: 1 - k * 1.6)
                }
                cheeks(0.6)
                // язычок выглядывает из-под улыбки
                let off = sz.width * 0.01
                var tng = Path()
                tng.move(to: CGPoint(x: cx + off - sz.width * 0.03, y: mouthY + sz.width * 0.04))
                tng.addQuadCurve(to: CGPoint(x: cx + off + sz.width * 0.03, y: mouthY + sz.width * 0.04),
                                 control: CGPoint(x: cx + off, y: mouthY + sz.width * 0.125))
                tng.closeSubpath()
                ctx.fill(tng, with: .color(tongue))
                smile(width: sz.width * 0.09, depth: sz.width * 0.09, offsetX: off)
            case .love:
                // глаза-сердечки бьются
                let beat = 1 + 0.1 * CGFloat(max(0, sin(t * 2 * .pi / 1.2)))
                for x in [cx - dx, cx + dx] {
                    ctx.fill(SpoonGlyph.heart(at: CGPoint(x: x, y: eyeY), size: eyeR * 1.5 * beat), with: .color(Color(hex: 0xE9457F)))
                }
                cheeks(0.8, 1.15)
                smile(width: sz.width * 0.08, depth: sz.width * 0.08)
            }
        }
    }
}

/// Значки рядом со Спуном: золотые искры (восторг, подмигивание), «!» (удивлён), сердечки (влюблён).
/// Рисуются на холсте шире тела и не двигаются вместе с ним. `t == 0` — расположение из макета.
private struct SpoonExtras: View {
    var emotion: SpoonEmotion
    var size: CGFloat
    var t: Double

    var body: some View {
        Canvas { ctx, sz in
            let w = size, h = size * 0.82
            let ox = (sz.width - w) / 2, oy = (sz.height - h) / 2
            let still = t == 0
            /// Точка в долях ширины и высоты тела, как в макете.
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + w * x, y: oy + h * y) }
            let gold = Color(hex: 0xFFD98A)

            switch emotion {
            case .wow:
                // искры мерцают и чуть вращаются, каждая в своём ритме
                let sparks: [(CGFloat, CGFloat, CGFloat, Color)] = [
                    (1.02, 0.08, 0.04, gold), (-0.04, 0.2, 0.03, gold), (0.95, 0.38, 0.023, Color(hex: 0xC9B6FF)),
                ]
                for (i, s) in sparks.enumerated() {
                    let tw = still ? 1 : 0.72 + 0.28 * sin(t * 5.2 + Double(i) * 2.1)
                    let rot = still ? 0 : sin(t * 1.6 + Double(i) * 1.3) * 0.45
                    ctx.fill(SpoonGlyph.spark(at: pt(s.0, s.1), size: max(2, w * s.2) * CGFloat(tw), rotation: rot),
                             with: .color(s.3.opacity(still ? 1 : 0.55 + 0.45 * tw)))
                }
            case .wink:
                // искра вспыхивает, пока глаз закрыт
                let k = still ? 1 : OrbFace.wink(t)
                guard k > 0.02 else { return }
                let rot = still ? 0 : sin(t * 2.2) * 0.4
                ctx.fill(SpoonGlyph.spark(at: pt(1.0, 0.25), size: max(2, w * 0.033) * CGFloat(0.35 + 0.65 * k), rotation: rot),
                         with: .color(gold.opacity(k)))
            case .oh:
                // фиолетовый «!» подпрыгивает вместе с рывком; рисуется фигурами, без шрифта
                let p = CGFloat(OrbFace.pop(t))
                let base = pt(1.02, 0.12)
                let y = base.y - p * w * 0.08
                let violet = Color(hex: 0x6A4FD0)
                let bw = max(1.6, w * 0.038)
                ctx.fill(Path(roundedRect: CGRect(x: base.x - bw / 2, y: y - w * 0.15, width: bw, height: w * 0.1),
                              cornerRadius: bw / 2), with: .color(violet))
                let dr = max(1, w * 0.021)
                ctx.fill(Path(ellipseIn: CGRect(x: base.x - dr, y: y - w * 0.02 - dr, width: dr * 2, height: dr * 2)), with: .color(violet))
            case .love:
                // сердечки всплывают вверх и тают, по очереди
                let hearts: [(CGFloat, CGFloat, CGFloat, Color)] = [
                    (1.0, 0.05, 0.04, Color(hex: 0xFF7FA8)), (-0.03, 0.18, 0.03, Color(hex: 0xC9B6FF)),
                    (0.93, 0.33, 0.023, Color(hex: 0xFFB3CB)),
                ]
                for (i, s) in hearts.enumerated() {
                    let p = still ? 0 : (t / 2.8 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    let alpha = still ? 1 : min(1, p / 0.15) * (1 - max(0, p - 0.45) / 0.55)
                    var c = pt(s.0, s.1)
                    c.y -= CGFloat(p) * w * 0.2
                    c.x += CGFloat(sin(p * 2 * .pi)) * w * 0.02
                    ctx.fill(SpoonGlyph.heart(at: c, size: max(2, w * s.2) * (1 + 0.15 * CGFloat(p))), with: .color(s.3.opacity(alpha)))
                }
            default:
                break
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Только для снимков (`-screen spoon-gallery`): все десять настроений Спуна сеткой 2×5 с подписями,
/// ниже — пять вариантов с предметами (прокручивается). Стоят в позах из макета; с `-spoon-live` двигаются.
/// В сетке настроений предметы выключены, чтобы снимок не зависел от дня.
struct SpoonGallery: View {
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(SpoonEmotion.allCases, id: \.self) { e in
                        SpoonGalleryCell(emotion: e, prop: SpoonProp.none, title: e.title)
                    }
                }
                SpoonPropsGrid()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.bloomCanvas)
    }
}

/// Только для снимков (`-screen spoon-props`): пять вариантов Спуна с предметами и они же на 44 pt, как на Главной.
struct SpoonPropsGallery: View {
    var body: some View {
        VStack(spacing: 20) {
            SpoonPropsGrid()
            HStack(spacing: 4) {
                ForEach(SpoonProp.allCases.filter { $0 != .none }, id: \.self) { p in
                    MoodOrb(emotion: p.emotion ?? .joy, size: 44, still: !SpoonEmotion.forcedIsLive, prop: p)
                }
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.bloomCanvas)
    }
}

private struct SpoonPropsGrid: View {
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(SpoonProp.allCases.filter { $0 != .none }, id: \.self) { p in
                SpoonGalleryCell(emotion: p.emotion ?? .joy, prop: p, title: p.title)
            }
        }
    }
}

private struct SpoonGalleryCell: View {
    var emotion: SpoonEmotion
    var prop: SpoonProp
    var title: String

    var body: some View {
        VStack(spacing: 4) {
            MoodOrb(emotion: emotion, size: 104, still: !SpoonEmotion.forcedIsLive, prop: prop)
            Text(title)
                .font(.app(size: 15, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
        }
    }
}

/// Маленькие «z» над спящим шаром: всплывают и тают.
private struct SleepZ: View {
    var size: CGFloat
    var t: Double
    var still: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ForEach(0..<2, id: \.self) { i in
                let p = still ? 0.0 : ((t / 2.4 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1))
                // Шрифт один и тот же на каждом кадре, растёт масштабом: создавать шрифт
                // заново 30 раз в секунду дорого (QA run-6, W9).
                // r38: в статичной позе две «z» выше и правее тела, как в макете: большая и маленькая.
                Text("z")
                    .font(.app(size: size * 0.28, weight: .semibold))
                    .scaleEffect(still ? (i == 0 ? 0.5 : 0.36) : (0.2 + 0.08 * CGFloat(p)) / 0.28, anchor: .bottomLeading)
                    .foregroundStyle(Color(hex: 0x6A5A8C))
                    .opacity(still ? (i == 0 ? 1 : 0.7) : sin(p * .pi))
                    .offset(x: still ? size * (i == 0 ? 0.22 : 0.32) : CGFloat(p) * size * 0.16,
                            y: still ? -size * (i == 0 ? 0.3 : 0.42) : -CGFloat(p) * size * 0.34)
            }
        }
        .frame(width: size * 0.34, height: size * 0.4, alignment: .bottomLeading)
        .offset(x: size * 0.02, y: -size * 0.02)
        .accessibilityHidden(true)
    }
}

// MARK: - Декорации Спуна (r38, шаг 2)

/// Один предмет рядом со Спуном или на нём. Сам Спун не меняется.
/// Имена совпадают со значениями аргумента запуска `-spoon-prop`.
enum SpoonProp: String, CaseIterable {
    /// без предмета
    case none
    /// спит на подушке
    case pillow
    /// спит в маске для сна
    case eyeMask = "eyemask"
    /// уютно, в тканевой маске
    case sheetMask = "mask"
    /// зевает, в тюрбане из полотенца
    case towel
    /// волнуется, рядом песочные часы
    case hourglass

    /// К какому настроению предмет относится; с другими не показывается.
    var emotion: SpoonEmotion? {
        switch self {
        case .none: nil
        case .pillow, .eyeMask: .sleep
        case .sheetMask: .cozy
        case .towel: .yawn
        case .hourglass: .worry
        }
    }

    /// Подпись в галерее.
    var title: String {
        switch self {
        case .none: L("Без предмета")
        case .pillow: L("На подушке")
        case .eyeMask: L("В маске для сна")
        case .sheetMask: L("В тканевой маске")
        case .towel: L("В тюрбане")
        case .hourglass: L("С часами")
        }
    }

    /// Автоматический выбор, стабильный в течение дня: ночью подушка и маска для сна чередуются по дням;
    /// тканевая маска (вечер) и тюрбан из полотенца (утро) появляются через день, в разные дни; часы у «волнуется» всегда.
    static func automatic(for emotion: SpoonEmotion, on date: Date = .now, calendar: Calendar = .current) -> SpoonProp {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        switch emotion {
        case .sleep: return day % 2 == 0 ? .pillow : .eyeMask
        case .cozy: return day % 2 == 0 ? .sheetMask : .none
        case .yawn: return day % 2 == 1 ? .towel : .none
        case .worry: return .hourglass
        default: return .none
        }
    }

    /// Только для снимков: `-spoon-prop none|pillow|eyemask|mask|towel|hourglass` — предмет у Спуна на Главной.
    static var forced: SpoonProp? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-spoon-prop"), i + 1 < args.count else { return nil }
        return SpoonProp(rawValue: args[i + 1])
    }
}

/// Слои, в которых рисуется предмет.
private enum SpoonPropLayer {
    /// позади тела, на полу (подушка)
    case back
    /// на теле под лицом (тканевая маска)
    case skin
    /// на теле поверх лица (маска для сна, полотенце)
    case wear
    /// перед телом, на полу (край подушки, песочные часы)
    case front
}

/// Холст предмета: шире тела, как у значков. Координаты — в долях ширины и высоты тела, как в эскизе.
/// `dim` — тёмная тема: белые предметы приглушаются, чтобы не слепили.
private struct SpoonPropCanvas: View {
    var prop: SpoonProp
    var layer: SpoonPropLayer
    var size: CGFloat
    var t: Double
    var dim: Bool

    /// Песок: цикл 9 с. 0…0,9 — пересыпается, дальше часы переворачиваются.
    private static let sandPeriod = 9.0

    var body: some View {
        Canvas { ctx, sz in
            let w = size, h = size * 0.82
            let ox = (sz.width - w) / 2, oy = (sz.height - h) / 2
            let still = t == 0
            let small = size < 60
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + w * x, y: oy + h * y) }
            let white = dim ? Color(hex: 0xDEDBE9) : Color.white
            let hair = max(0.8, w * 0.01)

            switch (prop, layer) {
            case (.pillow, .back):
                // мягкая бело-лавандовая подушка шире Спуна, чуть наискось
                var c = ctx
                let pivot = pt(0.5, 1.0)
                c.translateBy(x: pivot.x, y: pivot.y); c.rotate(by: .degrees(-3)); c.translateBy(x: -pivot.x, y: -pivot.y)
                let pillow = Self.pillowPath(pt)
                c.fill(pillow, with: .color(white))
                c.fill(pillow, with: .linearGradient(Gradient(colors: [Color(hex: 0xE9E0FF).opacity(0.35), Color(hex: 0xD9CCFF).opacity(dim ? 0.5 : 0.8)]),
                                                     startPoint: pt(0.5, 0.6), endPoint: pt(0.5, 1.12)))
                c.stroke(pillow, with: .color(Color(hex: dim ? 0xA79CCB : 0xDCD3F7)), lineWidth: hair * 1.2)
            case (.pillow, .front):
                // передний край подушки закрывает низ тела: Спун чуть «утонул»; по краям складки
                var c = ctx
                let pivot = pt(0.5, 1.0)
                c.translateBy(x: pivot.x, y: pivot.y); c.rotate(by: .degrees(-3)); c.translateBy(x: -pivot.x, y: -pivot.y)
                var clipped = c
                clipped.clip(to: Self.pillowPath(pt))
                var lip = Path()
                lip.move(to: pt(-0.2, 0.8))
                lip.addCurve(to: pt(0.5, 0.94), control1: pt(0.0, 0.8), control2: pt(0.22, 0.94))
                lip.addCurve(to: pt(1.2, 0.8), control1: pt(0.78, 0.94), control2: pt(1.0, 0.8))
                lip.addLine(to: pt(1.2, 1.3)); lip.addLine(to: pt(-0.2, 1.3)); lip.closeSubpath()
                clipped.fill(lip, with: .color(white))
                clipped.fill(lip, with: .linearGradient(Gradient(colors: [Color(hex: 0xE9E0FF).opacity(0.5), Color(hex: 0xD9CCFF).opacity(dim ? 0.5 : 0.8)]),
                                                        startPoint: pt(0.5, 0.86), endPoint: pt(0.5, 1.12)))
                // мягкая линия вмятины
                var dent = Path()
                dent.move(to: pt(0.06, 0.845))
                dent.addCurve(to: pt(0.5, 0.94), control1: pt(0.16, 0.9), control2: pt(0.3, 0.94))
                dent.addCurve(to: pt(0.94, 0.845), control1: pt(0.7, 0.94), control2: pt(0.84, 0.9))
                clipped.stroke(dent, with: .color(Color(hex: dim ? 0x9C90C4 : 0xCFC2F5).opacity(0.9)), style: StrokeStyle(lineWidth: hair * 1.2, lineCap: .round))
                guard !small else { return }
                // по одной мягкой складке с каждой стороны, от вмятины к краю
                var folds = Path()
                for (x, dir) in [(CGFloat(0.02), CGFloat(-1)), (CGFloat(0.98), CGFloat(1))] {
                    folds.move(to: pt(x, 0.9))
                    folds.addQuadCurve(to: pt(x + 0.075 * dir, 0.99), control: pt(x + 0.055 * dir, 0.9))
                }
                c.stroke(folds, with: .color(Color(hex: dim ? 0x9C90C4 : 0xCFC2F5).opacity(0.85)), style: StrokeStyle(lineWidth: hair * 1.2, lineCap: .round))

            case (.sheetMask, .skin):
                // белая полупрозрачная тканевая маска по форме тела, с вырезами под глаза и рот и «ушками» по бокам
                let rect = CGRect(x: ox + w * 0.1, y: oy + h * 0.13, width: w * 0.8, height: h * 0.78)
                var mask = MochiShape().path(in: rect)
                let eyeY = oy + h * 0.5, dx = w * 0.17, mouthY = eyeY + h * 0.15
                for x in [ox + w * 0.5 - dx, ox + w * 0.5 + dx] {
                    mask.addEllipse(in: CGRect(x: x - w * 0.095, y: eyeY - w * 0.085, width: w * 0.19, height: w * 0.13))
                }
                mask.addEllipse(in: CGRect(x: ox + w * 0.5 + w * 0.015 - w * 0.105, y: mouthY - w * 0.025, width: w * 0.21, height: w * 0.1))
                var ears = Path()
                for (x, dir) in [(rect.minX, CGFloat(-1)), (rect.maxX, CGFloat(1))] {
                    ears.move(to: CGPoint(x: x - dir * w * 0.02, y: eyeY - h * 0.02))
                    ears.addCurve(to: CGPoint(x: x - dir * w * 0.02, y: eyeY + h * 0.14),
                                  control1: CGPoint(x: x + dir * w * 0.075, y: eyeY - h * 0.02),
                                  control2: CGPoint(x: x + dir * w * 0.075, y: eyeY + h * 0.14))
                    ears.closeSubpath()
                }
                // в тёмной теме маска светлее остальных предметов: иначе на 44 pt она сереет
                let cloth = (dim ? Color(hex: 0xF2F0F7) : Color.white).opacity(0.9)
                let edge = Color(hex: dim ? 0x9FB4C4 : 0xC9E4E8)
                ctx.fill(ears, with: .color(cloth))
                ctx.stroke(ears, with: .color(edge), lineWidth: hair)
                ctx.fill(mask, with: .color(cloth), style: FillStyle(eoFill: true))
                ctx.stroke(mask, with: .color(edge), lineWidth: hair)
                // надрезы сверху и снизу, как у настоящей маски
                guard !small else { return }
                var slits = Path()
                slits.move(to: CGPoint(x: rect.midX, y: rect.minY)); slits.addLine(to: CGPoint(x: rect.midX, y: rect.minY + h * 0.09))
                slits.move(to: CGPoint(x: rect.midX, y: rect.maxY)); slits.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - h * 0.07))
                ctx.stroke(slits, with: .color(edge), style: StrokeStyle(lineWidth: hair, lineCap: .round))

            case (.eyeMask, .wear):
                let cx = ox + w * 0.5, eyeY = oy + h * 0.5, dx = w * 0.17
                let a = w * 0.34
                // резинка: идёт по телу до краёв
                var strapCtx = ctx
                strapCtx.clip(to: MochiShape().path(in: CGRect(x: ox, y: oy, width: w, height: h)))
                var strap = Path()
                strap.move(to: CGPoint(x: ox - w * 0.02, y: eyeY + h * 0.02))
                strap.addQuadCurve(to: CGPoint(x: ox + w * 1.02, y: eyeY + h * 0.02), control: CGPoint(x: cx, y: eyeY - h * 0.1))
                strapCtx.stroke(strap, with: .color(Color(hex: 0x7B5CE6)), lineWidth: max(1.2, w * 0.024))
                // сама маска: две мягкие «линзы» с выемкой под нос
                var m = Path()
                m.move(to: CGPoint(x: cx - a, y: eyeY - h * 0.05))
                m.addQuadCurve(to: CGPoint(x: cx, y: eyeY - h * 0.105), control: CGPoint(x: cx - a * 0.55, y: eyeY - h * 0.17))
                m.addQuadCurve(to: CGPoint(x: cx + a, y: eyeY - h * 0.05), control: CGPoint(x: cx + a * 0.55, y: eyeY - h * 0.17))
                m.addQuadCurve(to: CGPoint(x: cx + a * 0.55, y: eyeY + h * 0.135), control: CGPoint(x: cx + a * 1.08, y: eyeY + h * 0.12))
                m.addQuadCurve(to: CGPoint(x: cx, y: eyeY + h * 0.045), control: CGPoint(x: cx + a * 0.14, y: eyeY + h * 0.135))
                m.addQuadCurve(to: CGPoint(x: cx - a * 0.55, y: eyeY + h * 0.135), control: CGPoint(x: cx - a * 0.14, y: eyeY + h * 0.135))
                m.addQuadCurve(to: CGPoint(x: cx - a, y: eyeY - h * 0.05), control: CGPoint(x: cx - a * 1.08, y: eyeY + h * 0.12))
                m.closeSubpath()
                ctx.fill(m, with: .linearGradient(Gradient(colors: [Color(hex: 0x9C7EFF), Color(hex: 0x7C5BF0)]),
                                                  startPoint: CGPoint(x: cx, y: eyeY - h * 0.14), endPoint: CGPoint(x: cx, y: eyeY + h * 0.14)))
                ctx.stroke(m, with: .color(Color(hex: 0x6A4FD0).opacity(0.6)), lineWidth: hair)
                // белые дуги закрытых глаз на маске
                var arcs = Path()
                for x in [cx - dx, cx + dx] {
                    arcs.move(to: CGPoint(x: x - w * 0.055, y: eyeY + h * 0.01))
                    arcs.addQuadCurve(to: CGPoint(x: x + w * 0.055, y: eyeY + h * 0.01), control: CGPoint(x: x, y: eyeY + h * 0.01 + w * 0.06))
                }
                ctx.stroke(arcs, with: .color((dim ? Color(hex: 0xE4E0F0) : .white).opacity(0.95)),
                           style: StrokeStyle(lineWidth: max(1.2, w * 0.02), lineCap: .round))

            case (.towel, .wear):
                // тюрбан из полотенца на мокрые волосы: обёрнут низко, на лбу края сходятся внахлёст
                // перевёрнутой V (под ней виден лоб), сверху жгут уложен назад и чуть набок
                let line = Color(hex: dim ? 0x93AFB6 : 0xBFDDE2)
                let aqua = Color(hex: 0x85D0D1)
                // жгут: низкий валик поверх намотки, не выше 0,15 высоты тела
                var tail = Path()
                tail.move(to: pt(0.36, 0.02))
                tail.addCurve(to: pt(0.82, -0.125), control1: pt(0.4, -0.18), control2: pt(0.66, -0.18))
                tail.addCurve(to: pt(0.86, 0.08), control1: pt(0.94, -0.09), control2: pt(0.95, 0.02))
                tail.addLine(to: pt(0.4, 0.08))
                tail.closeSubpath()
                ctx.fill(tail, with: .color(white))
                ctx.fill(tail, with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xBFDDE2).opacity(dim ? 0.25 : 0.45)]),
                                                     startPoint: pt(0.5, -0.15), endPoint: pt(0.8, 0.02)))
                ctx.stroke(tail, with: .color(line), lineWidth: hair * 1.3)
                if !small {
                    // витки жгута и аква-полоска на его конце
                    var tailCtx = ctx
                    tailCtx.clip(to: tail)
                    var twists = Path()
                    for x in [CGFloat(0.47), 0.58, 0.69] {
                        twists.move(to: pt(x, -0.04))
                        twists.addQuadCurve(to: pt(x + 0.07, -0.15), control: pt(x + 0.01, -0.11))
                    }
                    tailCtx.stroke(twists, with: .color(line), style: StrokeStyle(lineWidth: hair * 1.1, lineCap: .round))
                    var band = Path()
                    band.move(to: pt(0.8, -0.16)); band.addQuadCurve(to: pt(0.93, 0.03), control: pt(0.84, -0.06))
                    tailCtx.stroke(band, with: .color(aqua.opacity(0.9)), lineWidth: max(1.2, w * 0.024))
                }
                // намотка: закрывает макушку, по бокам спускается низко; нижний край перевёрнутой V
                let apex = pt(0.47, 0.1)
                var wrap = Path()
                wrap.move(to: pt(0.0, 0.37))
                wrap.addCurve(to: pt(1.0, 0.37), control1: pt(0.0, -0.18), control2: pt(1.0, -0.18))
                wrap.addQuadCurve(to: apex, control: pt(0.72, 0.31))
                wrap.addQuadCurve(to: pt(0.0, 0.37), control: pt(0.27, 0.31))
                wrap.closeSubpath()
                ctx.fill(wrap, with: .color(white))
                ctx.fill(wrap, with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xBFDDE2).opacity(dim ? 0.2 : 0.35)]),
                                                     startPoint: pt(0.3, 0.0), endPoint: pt(0.8, 0.3)))
                var wrapCtx = ctx
                wrapCtx.clip(to: wrap)
                // аква-полоска вдоль нижнего края каждого полотнища; правое лежит поверх левого
                let stripeWidth = max(1.3, w * 0.028)
                var left = Path()
                left.move(to: pt(-0.02, 0.31)); left.addQuadCurve(to: pt(0.5, 0.03), control: pt(0.27, 0.25))
                wrapCtx.stroke(left, with: .color(aqua.opacity(0.9)), lineWidth: stripeWidth)
                // правое полотнище: от правого бока через лоб уходит по диагонали вверх-влево (линия нахлёста)
                var over = Path()
                over.move(to: pt(1.0, 0.37))
                over.addQuadCurve(to: apex, control: pt(0.72, 0.31))
                over.addQuadCurve(to: pt(0.3, -0.02), control: pt(0.38, 0.05))
                over.addLine(to: pt(0.5, -0.3)); over.addLine(to: pt(1.1, -0.3)); over.addLine(to: pt(1.1, 0.37))
                over.closeSubpath()
                var overCtx = wrapCtx
                overCtx.clip(to: over)
                overCtx.fill(over, with: .color(white))
                overCtx.fill(over, with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xBFDDE2).opacity(dim ? 0.2 : 0.35)]),
                                                         startPoint: pt(0.3, 0.0), endPoint: pt(0.8, 0.3)))
                var right = Path()
                right.move(to: pt(1.02, 0.31))
                right.addQuadCurve(to: pt(0.44, 0.045), control: pt(0.72, 0.25))
                right.addQuadCurve(to: pt(0.3, -0.07), control: pt(0.36, 0.0))
                overCtx.stroke(right, with: .color(aqua.opacity(0.9)), lineWidth: stripeWidth)
                var lap = Path()
                lap.move(to: apex); lap.addQuadCurve(to: pt(0.3, -0.02), control: pt(0.38, 0.05))
                wrapCtx.stroke(lap, with: .color(line), style: StrokeStyle(lineWidth: hair * 1.3, lineCap: .round))
                if !small {
                    // мягкая складка намотки на правом полотнище
                    var fold = Path()
                    fold.move(to: pt(0.9, 0.2)); fold.addQuadCurve(to: pt(0.6, 0.02), control: pt(0.78, 0.07))
                    wrapCtx.stroke(fold, with: .color(line.opacity(0.8)), style: StrokeStyle(lineWidth: hair, lineCap: .round))
                }
                ctx.stroke(wrap, with: .color(line), lineWidth: hair * 1.3)

            case (.hourglass, .front):
                // маленькие золотистые песочные часы справа внизу, стоят на полу
                let period = Self.sandPeriod
                let phase = still ? 0.36 : t.truncatingRemainder(dividingBy: period) / period
                let f = CGFloat(min(1, phase / 0.9))                       // сколько песка пересыпалось
                let flip = still ? 0 : max(0, (phase - 0.9) / 0.1)         // 0…1 — переворот в конце цикла
                // изредка покачиваются: короткая затухающая дрожь в середине цикла
                var wobble = 0.0
                if !still, phase > 0.45, phase < 0.53 {
                    let x = (phase - 0.45) / 0.08
                    wobble = sin(x * .pi * 4) * 9 * (1 - x)
                }
                let H = w * 0.27, a = w * 0.07, cap = max(1.4, w * 0.03)
                let base = pt(1.05, 1.0)
                // тень на полу
                var sh = ctx
                sh.addFilter(.blur(radius: w * 0.015))
                sh.fill(Path(ellipseIn: CGRect(x: base.x - a * 1.2, y: base.y - w * 0.012, width: a * 2.4, height: w * 0.035)),
                        with: .color(Color(hex: 0x6B4FD0).opacity(0.16)))
                var c = ctx
                c.translateBy(x: base.x, y: base.y)
                c.rotate(by: .degrees(4 + wobble))
                c.translateBy(x: 0, y: -H / 2)
                c.rotate(by: .degrees(180 * (0.5 - 0.5 * cos(flip * .pi))))
                let T = H / 2 - cap, g = a * 0.8, n = max(0.5, w * 0.012)
                var glass = Path()
                glass.move(to: CGPoint(x: -g, y: -T)); glass.addLine(to: CGPoint(x: g, y: -T))
                glass.addCurve(to: CGPoint(x: n, y: 0), control1: CGPoint(x: g, y: -T * 0.35), control2: CGPoint(x: n, y: -T * 0.3))
                glass.addCurve(to: CGPoint(x: g, y: T), control1: CGPoint(x: n, y: T * 0.3), control2: CGPoint(x: g, y: T * 0.35))
                glass.addLine(to: CGPoint(x: -g, y: T))
                glass.addCurve(to: CGPoint(x: -n, y: 0), control1: CGPoint(x: -g, y: T * 0.35), control2: CGPoint(x: -n, y: T * 0.3))
                glass.addCurve(to: CGPoint(x: -g, y: -T), control1: CGPoint(x: -n, y: -T * 0.3), control2: CGPoint(x: -g, y: -T * 0.35))
                glass.closeSubpath()
                c.fill(glass, with: .color(white.opacity(0.92)))
                var sand = c
                sand.clip(to: glass)
                let gold = Color(hex: 0xEBC25A)
                // верхняя колба пустеет, в нижней растёт горка
                let top = -T * 0.72 * (1 - f)
                sand.fill(Path(CGRect(x: -g, y: top, width: g * 2, height: -top)), with: .color(gold))
                let pile = T * (0.12 + 0.6 * f)
                var mound = Path()
                mound.move(to: CGPoint(x: -g, y: T))
                mound.addQuadCurve(to: CGPoint(x: g, y: T), control: CGPoint(x: 0, y: T - pile * 2))
                mound.closeSubpath()
                sand.fill(mound, with: .color(gold))
                if f < 1, flip == 0, !small {
                    sand.fill(Path(CGRect(x: -n * 0.5, y: 0, width: n, height: T)), with: .color(gold))
                }
                c.stroke(glass, with: .color(Color(hex: 0xD2BC6E)), lineWidth: hair)
                let frame = Color(hex: 0xB8963C)
                for y in [-H / 2, H / 2 - cap] {
                    c.fill(Path(roundedRect: CGRect(x: -a, y: y, width: a * 2, height: cap), cornerRadius: cap / 2), with: .color(frame))
                }
            default:
                break
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Контур подушки: пухлый скруглённый прямоугольник, без торчащих уголков.
    private static func pillowPath(_ pt: (CGFloat, CGFloat) -> CGPoint) -> Path {
        let a = pt(-0.13, 0.66), b = pt(1.13, 1.1)
        let rect = CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
        return Path(roundedRect: rect, cornerRadius: rect.height * 0.42, style: .continuous)
    }
}

// MARK: - Готовые компоновки

/// Группа из трёх персонажей, как на пине «Let's glow together».
struct BlobTrio: View {
    var size: CGFloat = 56
    var floats = true
    var body: some View {
        ZStack {
            BlobCharacter(shape: .flower, palette: .peach, face: .happy, size: size * 0.9, floats: floats)
                .offset(x: -size * 0.62, y: size * 0.12)
            BlobCharacter(shape: .flower, palette: .pink, face: .smile, size: size * 1.05, floats: floats)
                .offset(y: -size * 0.08)
            BlobCharacter(shape: .pillow, palette: .violet, face: .wink, size: size * 0.62, floats: floats)
                .offset(x: size * 0.66, y: size * 0.18)
        }
        .frame(width: size * 2.4, height: size * 1.2)
        .accessibilityHidden(true)
    }
}

/// Пустое состояние с персонажем и одной фразой.
struct BlobEmptyState: View {
    var shape: BlobShape = .cloud
    var palette: BlobPalette = .sky
    var face: BlobFace = .sleepy
    var text: String
    var body: some View {
        VStack(spacing: 14) {
            TravelOrb(size: 76)
            Text(text).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

struct MascotGallery: View {
    private let faces: [BlobFace] = [.happy, .smile, .sleepy, .surprised, .wink]
    private let palettes = BlobPalette.allCases
    private let shapes = BlobShape.allCases
    var body: some View {
        VStack(spacing: 22) {
            BlobTrio(size: 64, floats: false)
            ForEach(0..<5, id: \.self) { i in
                HStack(spacing: 12) {
                    ForEach(0..<5, id: \.self) { j in
                        BlobCharacter(shape: shapes[j], palette: palettes[i], face: faces[(i + j) % 5], size: 56)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }
}
