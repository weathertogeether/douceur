import SwiftUI
import WidgetKit

@main
struct DouceurWidgetBundle: WidgetBundle {
    var body: some Widget { ExpiryWidget() }
}

// MARK: - Данные

struct ExpiryEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct ExpiryProvider: TimelineProvider {
    func placeholder(in context: Context) -> ExpiryEntry { ExpiryEntry(date: .now, snapshot: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (ExpiryEntry) -> Void) {
        // В галерее виджетов показываем пример, а не пустой экран.
        completion(ExpiryEntry(date: .now, snapshot: context.isPreview ? .sample : WidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ExpiryEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        // Число дней меняется в полночь: по записи на каждый день недели вперёд.
        var entries = [ExpiryEntry(date: .now, snapshot: snapshot)]
        for offset in 1...7 {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                entries.append(ExpiryEntry(date: day, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

extension WidgetSnapshot {
    static var sample: WidgetSnapshot {
        let day: (Int) -> Date = { Calendar.current.date(byAdding: .day, value: $0, to: .now) ?? .now }
        return WidgetSnapshot(isPro: true, items: [
            .init(uid: "1", name: L("Увлажняющий крем"), brand: "Douceur", expiry: day(5)),
            .init(uid: "2", name: L("Сыворотка"), brand: "Douceur", expiry: day(12)),
            .init(uid: "3", name: L("Тонер"), brand: "Douceur", expiry: day(24)),
            .init(uid: "4", name: L("Шампунь"), brand: "Douceur", expiry: day(41)),
        ])
    }
}

// MARK: - Виджет

struct ExpiryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: ExpiryProvider()) { entry in
            // Виджет следует теме, выбранной в приложении, а не только системной (отзыв на сборку 33).
            let forced = entry.snapshot?.theme.flatMap { $0 == "dark" ? ColorScheme.dark : ($0 == "light" ? .light : nil) }
            ExpiryWidgetView(entry: entry).modifier(ForcedScheme(scheme: forced))
                .containerBackground(for: .widget) { WidgetGel().modifier(ForcedScheme(scheme: forced)) }
        }
        .configurationDisplayName(L("Ближайший срок"))
        .description(L("Сколько дней осталось у средства, которое закончится первым."))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Тихий гель (решение 01.01): в светлой теме прозрачнее, в тёмной приглушён.
/// В прозрачном и тонированном виде экрана «Домой» система заменяет фон стеклом сама.
private struct WidgetGel: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        (dark ? Color(red: 0.09, green: 0.20, blue: 0.27) : Color.white)
            .overlay {
                if let image = UIImage(named: dark ? "home-gel-night.jpg" : "cover-aqua-gel.jpg") {
                    Image(uiImage: image).resizable().scaledToFill().opacity(dark ? 0.5 : 0.42)
                }
            }
    }
}

private struct ForcedScheme: ViewModifier {
    let scheme: ColorScheme?
    func body(content: Content) -> some View {
        if let scheme { content.environment(\.colorScheme, scheme) } else { content }
    }
}

private enum Ink {
    static func main(_ scheme: ColorScheme) -> Color { scheme == .dark ? .white : Color(red: 0.086, green: 0.078, blue: 0.11) }
    static func muted(_ scheme: ColorScheme) -> Color { scheme == .dark ? .white.opacity(0.82) : Color(red: 0.30, green: 0.33, blue: 0.38) }
}

private extension Font {
    static func widget(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        UIFont(name: "Manrope", size: size) == nil ? .system(size: size, weight: weight) : .custom("Manrope", size: size).weight(weight)
    }
}

struct ExpiryWidgetView: View {
    let entry: ExpiryEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, snapshot.isPro {
                let board = snapshot.board(now: entry.date)
                if let hero = board.hero {
                    if family == .systemMedium {
                        medium(hero: hero, rest: board.rest)
                    } else {
                        small(hero: hero)
                    }
                } else {
                    message(title: L("Сроков пока нет"), text: L("Укажите срок в карточке средства"))
                }
            } else if entry.snapshot != nil {
                message(title: L("Виджет в Pro"), text: L("Откройте Douceur, чтобы посмотреть"))
            } else {
                message(title: "Douceur", text: L("Откройте приложение, и здесь появятся сроки"))
            }
        }
        .foregroundStyle(Ink.main(scheme))
        .widgetURL(url)
    }

    private var url: URL? {
        guard let snapshot = entry.snapshot, snapshot.isPro, let hero = snapshot.board(now: entry.date).hero else {
            return URL(string: "douceur://home")
        }
        return URL(string: "douceur://product/\(hero.uid)")
    }

    // MARK: Части

    private func heroBlock(_ hero: WidgetSnapshot.Item) -> some View {
        let days = hero.days(now: entry.date)
        return VStack(alignment: .leading, spacing: 0) {
            Text(days < 0 ? L("Срок вышел") : L("Ближайший срок"))
                .font(.widget(12.5, .medium)).foregroundStyle(Ink.muted(scheme))
            Group {
                let digits = "\(abs(days))"
                let label = Text(days == 0 ? L("сегодня") : (days < 0 ? L("\(WidgetSnapshot.daysWord(days)) назад") : WidgetSnapshot.daysWord(days)))
                    .font(.widget(13, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                if digits.count > 2 {
                    // Три цифры и больше: число мельче, подпись под ним, иначе не помещается рядом со Спуном.
                    VStack(alignment: .leading, spacing: 5) {
                        WidgetDots(text: digits, size: digits.count > 3 ? 24 : 32, color: Ink.main(scheme)).widgetAccentable()
                        label
                    }
                } else {
                    HStack(alignment: .bottom, spacing: 7) {
                        WidgetDots(text: digits, size: 53, color: Ink.main(scheme)).widgetAccentable()
                        label.padding(.bottom, -2)
                    }
                }
            }
            .padding(.top, 10)
            Spacer(minLength: 4)
            Text(hero.name).font(.widget(14, .semibold)).lineLimit(1)
            if !hero.brand.isEmpty {
                Text(hero.brand).font(.widget(12.5)).foregroundStyle(Ink.muted(scheme)).lineLimit(1).padding(.top, 1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(heroAccessibility(hero, days: days))
    }

    private func heroAccessibility(_ hero: WidgetSnapshot.Item, days: Int) -> String {
        let name = hero.brand.isEmpty ? hero.name : "\(hero.name), \(hero.brand)"
        if days < 0 { return L("Срок вышел \(-days) \(WidgetSnapshot.daysWord(days)) назад: \(name)") }
        if days == 0 { return L("Срок выходит сегодня: \(name)") }
        return L("Ближайший срок через \(days) \(WidgetSnapshot.daysWord(days)): \(name)")
    }

    private func small(hero: WidgetSnapshot.Item) -> some View {
        heroBlock(hero)
            .overlay(alignment: .topTrailing) { Spun(size: 40, sad: hero.days(now: entry.date) < 0).padding(.top, 26) }
    }

    private func medium(hero: WidgetSnapshot.Item, rest: [WidgetSnapshot.Item]) -> some View {
        HStack(alignment: .top, spacing: 14) {
            heroBlock(hero).frame(width: 138)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Spun(size: 30, sad: hero.days(now: entry.date) < 0)
                    Text(phrase(hero: hero))
                        .font(.widget(12.5, .medium))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(scheme == .dark ? Color(red: 0.20, green: 0.17, blue: 0.31) : Color(red: 0.93, green: 0.90, blue: 0.98),
                                    in: Capsule())
                }
                .padding(.bottom, 7)
                if rest.isEmpty {
                    Text(L("Других сроков в ближайшее время нет"))
                        .font(.widget(12.5)).foregroundStyle(Ink.muted(scheme))
                        .padding(.top, 6)
                } else {
                    ForEach(rest.prefix(3)) { item in row(item) }
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// Спун говорит на «ты».
    private func phrase(hero: WidgetSnapshot.Item) -> String {
        let days = hero.days(now: entry.date)
        if days < 0 { return L("Тут срок вышел") }
        if days <= 7 { return L("Загляни в сроки") }
        return L("Всё спокойно")
    }

    private func row(_ item: WidgetSnapshot.Item) -> some View {
        let days = item.days(now: entry.date)
        return VStack(spacing: 0) {
            Rectangle().fill(Ink.main(scheme).opacity(scheme == .dark ? 0.22 : 0.12)).frame(height: 1)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                // Только название: бренд в строку не помещается.
                Text(item.name).font(.widget(13.5, .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Text(days < 0 ? L("вышел") : (days == 0 ? L("сегодня") : L("\(days) дн")))
                    .font(.widget(12.5, .medium)).foregroundStyle(Ink.muted(scheme))
                    .fixedSize()
            }
            .padding(.vertical, 6)
        }
    }

    private func message(title: String, text: String) -> some View {
        VStack(spacing: 6) {
            Spun(size: 44)
            Text(title).font(.widget(14, .semibold))
            Text(text).font(.widget(12.5)).foregroundStyle(Ink.muted(scheme))
                .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Спун – картинкой, которую приложение положило в общую папку. Пока её нет, лавандовый кружок.
private struct Spun: View {
    var size: CGFloat
    /// Срок вышел: Спун грустит, как на главной.
    var sad = false

    var body: some View {
        Group {
            if let folder = WidgetSnapshot.folder,
               let image = (sad ? UIImage(contentsOfFile: folder.appendingPathComponent(WidgetSnapshot.spunSadFileName).path) : nil)
                ?? UIImage(contentsOfFile: folder.appendingPathComponent(WidgetSnapshot.spunFileName).path) {
                fullColor(Image(uiImage: image).resizable()).scaledToFit()
            } else {
                Circle().fill(LinearGradient(colors: [Color(red: 0.78, green: 0.70, blue: 1), Color(red: 0.96, green: 0.72, blue: 0.86)],
                                             startPoint: .top, endPoint: .bottom))
            }
        }
        .frame(width: size * 1.3, height: size * 1.15)
        .accessibilityHidden(true)
    }

    /// В тонированном виде экрана «Домой» Спун остаётся цветным.
    @ViewBuilder private func fullColor(_ image: Image) -> some View {
        if #available(iOS 18.0, *) {
            image.widgetAccentedRenderingMode(.fullColor)
        } else {
            image
        }
    }
}

/// Цифры квадратными точками, как на главной.
private struct WidgetDots: View {
    var text: String
    var size: CGFloat
    var color: Color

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
    ]

    var body: some View {
        let glyphs = text.compactMap { Self.glyphs[$0] }
        let cell = size / 7
        let columns = glyphs.count * 5 + max(glyphs.count - 1, 0)
        Canvas { context, _ in
            let dot = cell * 0.8
            var x: CGFloat = 0
            for glyph in glyphs {
                for (r, line) in glyph.enumerated() {
                    for (c, ch) in line.enumerated() where ch == "1" {
                        let rect = CGRect(x: x + CGFloat(c) * cell, y: CGFloat(r) * cell, width: dot, height: dot)
                        context.fill(Path(roundedRect: rect, cornerRadius: dot * 0.12), with: .color(color))
                    }
                }
                x += 6 * cell
            }
        }
        .frame(width: CGFloat(columns) * cell, height: size)
    }
}
