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

/// Тело шара: лавандовая основа, внутри медленно переливаются розовый, персик и фиолетовый. Без 3D-блика.
private struct OrbShell: View {
    var size: CGFloat
    var swirl: Bool

    var body: some View {
        let h = size * 0.82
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
        }
        .frame(width: size, height: h)
    }

    private func blob(_ color: Color, x: CGFloat, y: CGFloat, r: CGFloat) -> some View {
        Circle().fill(color.opacity(0.85))
            .frame(width: size * r * 2, height: size * r * 2)
            .offset(x: size * x, y: size * y)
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
            OrbFace(mood: face, size: size, t: 0, sleepingZ: false)
                .frame(width: size, height: h)
        }
        .frame(width: size, height: h)
        .compositingGroup()
        .shadow(color: Color(hex: 0x9B82FF).opacity(0.22), radius: size * 0.14, y: size * 0.1)
        .scaleEffect(moving && breathe ? 1.035 : 1, anchor: .bottom)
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
        case .morning: ["Рад тебя видеть! Надеюсь, тебе снилось что-то хорошее 💜",
                        "Я тут всю ночь полку сторожил, всё на месте!",
                        "Стакан воды до кофе, а? Коже будет приятно",
                        "Проснулся раньше тебя и уже соскучился 🥰",
                        "Не торопись сегодня. Красивое утро не любит спешки",
                        "SPF не забудь, даже если за окном пасмурно. Я проверю!",
                        "Ура, новый день! Я уже на месте",
                        "Сегодня точно будет хороший день, я чувствую ☀️"]
        case .day: ["Не забывай отдыхать между делами, кожа от стресса тускнеет!",
                    "Сделай пару глотков воды. Кожа скажет спасибо, а я порадуюсь 💧",
                    "Улыбнись хоть разок, тебе идёт",
                    "Я тут посчитал баночки. Все на месте, никто не сбежал",
                    "Если день тяжёлый, вечером устроим себе спа. Договорились? 🫶",
                    "Посмотри в окно минутку. Глазам тоже нужен отдых",
                    "Ты сегодня молодец. Просто так, напоминаю 🤍",
                    "Руки помыть, крем нанести, плечи расслабить. Вот, уже лучше"]
        case .evening: ["Давай сделаем масочки перед сном? 🧖",
                        "Пора смыть день. Всё лишнее пусть уходит вместе с пенкой",
                        "Вечер без спешки, это лучший вечер",
                        "Я уже зеваю, а ты как?",
                        "Крем, бальзам для губ и спать. План идеальный",
                        "Сегодня было много всего. Можно выдохнуть",
                        "Включим что-нибудь уютное и нанесём что-нибудь приятное?",
                        "Полка готова ко сну. А ты? 🌙"]
        case .night: ["Я останусь тут на полке, спать не буду, буду следить!",
                      "Хр-р… Я не сплю. Просто глаза отдыхают",
                      "Сладких снов. Полку я посторожу 💤",
                      "Хороший сон лучше любой сыворотки, честно 💜",
                      "Шшш, баночки уже спят. И тебе пора",
                      "Если не спится, я тоже тут. Но лучше спи",
                      "Завтра будет новый день и новый уход. А сейчас подушка",
                      "Тихо-тихо. Только ночной крем не забудь…"]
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
        case .morning: "Доброе утро"
        case .day: "Добрый день"
        case .evening: "Добрый вечер"
        case .night: "Доброй ночи"
        }
    }
}

/// Тот же шар, но живой — рядом с приветствием на Главной.
/// Утро: щурится, зевает и потягивается. День: улыбается, подпрыгивает, моргает.
/// Вечер: сидит, довольная полуулыбка, румянец, медленно покачивается. Ночь: спит, «z», дышит.
/// Рук нет — всё глазами, ртом, румянцем и формой тела. С «Уменьшением движения» — статичная поза.
struct MoodOrb: View {
    var mood: OrbMood
    var size: CGFloat = 52
    /// r9: на полке есть просрочка — Спун грустит (глаза-капельки вниз, маленький ротик-скобка, слезинка).
    var isSad = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSince(start)
            orb(t: t)
        }
        .frame(width: size * 1.3, height: size * 1.15)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if isSad { return "Спун грустит: на полке есть просроченное" }
        return switch mood {
        case .morning: "Шарик просыпается"
        case .day: "Шарик улыбается"
        case .evening: "Шарик отдыхает"
        case .night: "Шарик спит"
        }
    }

    private func orb(t: Double) -> some View {
        let h = size * 0.82
        let m = motion(t: t)
        return ZStack {
            OrbShell(size: size, swirl: false)
                .hueRotation(.degrees(sin(t * 2 * .pi / 9) * 6))
            OrbFace(mood: mood, size: size, t: t, sleepingZ: false, isSad: isSad)
                .frame(width: size, height: h)
        }
        .frame(width: size, height: h)
        .compositingGroup()
        .shadow(color: Color(hex: 0x9B82FF).opacity(0.2), radius: size * 0.12, y: size * 0.08)
        .scaleEffect(x: m.sx, y: m.sy, anchor: .bottom)
        .rotationEffect(.degrees(m.tilt), anchor: .bottom)
        .offset(y: m.dy)
        .overlay(alignment: .topTrailing) {
            if mood == .night, !isSad { SleepZ(size: size, t: t, still: reduceMotion) }
        }
    }

    private struct Motion { var sx: CGFloat = 1, sy: CGFloat = 1, tilt: Double = 0, dy: CGFloat = 0 }

    private func motion(t: Double) -> Motion {
        var m = Motion()
        if isSad {
            // медленно «вздыхает»: чуть оседает и покачивается
            let b = sin(t * 2 * .pi / 4.6)
            m.sy = 1 - 0.035 * CGFloat(max(0, b))
            m.sx = 1 + 0.02 * CGFloat(max(0, b))
            m.tilt = sin(t * 2 * .pi / 9) * 2.5
            return m
        }
        switch mood {
        case .morning:
            // потягивание во время зевка: вытягивается вверх, сужается
            let y = OrbFace.yawn(t)
            m.sy = 1 + 0.08 * y
            m.sx = 1 - 0.04 * y
            m.tilt = sin(t * 2 * .pi / 7) * 2 * (1 - y)
        case .day:
            // лёгкое подпрыгивание со сжатием при приземлении
            let period = 1.8
            let phase = (t.truncatingRemainder(dividingBy: period)) / period
            let hop = max(0, sin(phase * 2 * .pi))            // 0…1…0 в первой половине
            let land = max(0, -sin(phase * 2 * .pi))           // вторая половина — на земле
            m.dy = -CGFloat(hop) * size * 0.09
            m.sy = 1 + 0.04 * CGFloat(hop) - 0.06 * CGFloat(pow(land, 3))
            m.sx = 1 - 0.02 * CGFloat(hop) + 0.05 * CGFloat(pow(land, 3))
        case .evening:
            m.tilt = sin(t * 2 * .pi / 4.2) * 5
            m.sy = 1 + 0.012 * sin(t * 2 * .pi / 4.2 * 2)
        case .night:
            let b = sin(t * 2 * .pi / 3.4)
            m.sy = 1 + 0.03 * b
            m.sx = 1 - 0.01 * b
        }
        return m
    }
}

/// Личико шара под настроение. `t` — время анимации в секундах.
private struct OrbFace: View {
    var mood: OrbMood
    var size: CGFloat
    var t: Double
    var sleepingZ: Bool
    var isSad = false

    /// Зевок: раз в 6 с, плавно 0 → 1 → 0 за ~1,6 с.
    static func yawn(_ t: Double) -> Double {
        let period = 6.0
        let local = t.truncatingRemainder(dividingBy: period) - 3.6
        guard local > 0, local < 1.6 else { return t == 0 ? 0.35 : 0 }
        let x = local / 1.6
        return sin(x * .pi)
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
            let cx = sz.width / 2
            let eyeY = sz.height * 0.5, dx = sz.width * 0.17, w = sz.width * 0.065
            let lw = max(1.4, sz.width * 0.026)
            let style = StrokeStyle(lineWidth: lw, lineCap: .round)
            let mouthY = eyeY + sz.height * 0.15

            func closedArc(_ x: CGFloat, down: Bool, depth: CGFloat = 1.2) {
                var p = Path()
                p.move(to: CGPoint(x: x - w, y: eyeY))
                p.addQuadCurve(to: CGPoint(x: x + w, y: eyeY), control: CGPoint(x: x, y: eyeY + (down ? w * depth : -w * depth)))
                ctx.stroke(p, with: .color(ink), style: style)
            }
            func openEye(_ x: CGFloat, open: Double) {
                let r = sz.width * 0.045
                let hgt = r * 2.4 * CGFloat(open)
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: eyeY - hgt / 2, width: r * 2, height: max(hgt, lw))), with: .color(ink))
            }
            func cheeks(_ alpha: Double, _ scale: CGFloat = 1) {
                var c = ctx
                c.addFilter(.blur(radius: 1.5))
                let cw = sz.width * 0.16 * scale, ch = sz.width * 0.095 * scale
                for x in [cx - dx * 1.55, cx + dx * 1.55] {
                    c.fill(Path(ellipseIn: CGRect(x: x - cw / 2, y: eyeY + sz.height * 0.1, width: cw, height: ch)),
                           with: .color(Color(hex: 0xFF7FA8).opacity(alpha)))
                }
            }
            func smile(width: CGFloat, depth: CGFloat, offsetX: CGFloat = 0, tilt: CGFloat = 0) {
                var m = Path()
                m.move(to: CGPoint(x: cx - width + offsetX, y: mouthY + tilt))
                m.addQuadCurve(to: CGPoint(x: cx + width + offsetX, y: mouthY - tilt),
                               control: CGPoint(x: cx + offsetX, y: mouthY + depth))
                ctx.stroke(m, with: .color(ink), style: style)
            }

            if isSad {
                // Глаза открыты, но чуть опущены; над ними — бровки «домиком».
                let b = blink(t)
                openEye(cx - dx, open: b * 0.85); openEye(cx + dx, open: b * 0.85)
                for (x, dir) in [(cx - dx, CGFloat(1)), (cx + dx, CGFloat(-1))] {
                    var brow = Path()
                    let by = eyeY - sz.width * 0.1
                    brow.move(to: CGPoint(x: x - w * dir * 1.1, y: by + w * 0.55))
                    brow.addLine(to: CGPoint(x: x + w * dir * 0.9, y: by - w * 0.15))
                    ctx.stroke(brow, with: .color(ink.opacity(0.8)), style: StrokeStyle(lineWidth: lw * 0.85, lineCap: .round))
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
                let fall = t == 0 ? 0.45 : cycle
                let tr = sz.width * 0.03
                let tx = cx + dx + w * 0.2, ty = eyeY + sz.width * 0.07 + CGFloat(fall) * sz.width * 0.08
                var tear = Path()
                tear.move(to: CGPoint(x: tx, y: ty - tr * 1.7))
                tear.addQuadCurve(to: CGPoint(x: tx + tr, y: ty), control: CGPoint(x: tx + tr * 0.9, y: ty - tr * 0.9))
                tear.addArc(center: CGPoint(x: tx, y: ty), radius: tr, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                tear.addQuadCurve(to: CGPoint(x: tx, y: ty - tr * 1.7), control: CGPoint(x: tx - tr * 0.9, y: ty - tr * 0.9))
                ctx.fill(tear, with: .color(Color(hex: 0x8FB6FF).opacity(0.95 * (1 - max(0, fall - 0.7) / 0.3))))
                return
            }
            switch mood {
            case .night:
                closedArc(cx - dx, down: true); closedArc(cx + dx, down: true)
                cheeks(0.55)
            case .morning:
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
                ctx.fill(Path(ellipseIn: CGRect(x: cx - mw, y: mouthY - mh * 0.4, width: mw * 2, height: mh)),
                         with: .color(ink.opacity(0.85)))
            case .day:
                let b = blink(t)
                openEye(cx - dx, open: b); openEye(cx + dx, open: b)
                cheeks(0.5)
                smile(width: sz.width * 0.1, depth: sz.width * 0.1)
            case .evening:
                // довольные глаза-дуги вверх («^^»), полуулыбка, румянец ярче
                closedArc(cx - dx, down: false, depth: 0.9); closedArc(cx + dx, down: false, depth: 0.9)
                cheeks(0.75, 1.1)
                smile(width: sz.width * 0.075, depth: sz.width * 0.06, offsetX: sz.width * 0.015, tilt: sz.width * 0.012)
            }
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
                let p = still ? (i == 0 ? 0.4 : 0.0) : ((t / 2.4 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1))
                // Шрифт один и тот же на каждом кадре, растёт масштабом: создавать шрифт
                // заново 30 раз в секунду дорого (QA run-6, W9).
                Text("z")
                    .font(.app(size: size * 0.28, weight: .semibold))
                    .scaleEffect((0.2 + 0.08 * CGFloat(p)) / 0.28, anchor: .bottomLeading)
                    .foregroundStyle(Color(hex: 0x6A5A8C))
                    .opacity(still ? (i == 0 ? 0.8 : 0) : sin(p * .pi))
                    .offset(x: CGFloat(p) * size * 0.16, y: -CGFloat(p) * size * 0.34)
            }
        }
        .frame(width: size * 0.34, height: size * 0.4, alignment: .bottomLeading)
        .offset(x: size * 0.02, y: -size * 0.02)
        .accessibilityHidden(true)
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
