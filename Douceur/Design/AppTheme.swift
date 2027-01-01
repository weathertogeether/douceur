import SwiftUI
import SwiftData
import UIKit

extension Color {
    static let appCanvas = Color(red: 0.975, green: 0.970, blue: 0.983)
    static let appPaper = Color(red: 0.998, green: 0.997, blue: 1.0)
    static let appInk = Color(red: 0.105, green: 0.098, blue: 0.122)
    static let appSecondary = Color(red: 0.27, green: 0.25, blue: 0.33)
    static let appFaint = Color(red: 0.91, green: 0.90, blue: 0.925)
    static let appDotEmpty = Color(red: 0.64, green: 0.61, blue: 0.72)
    /// Мягкое свечение фона старых экранов: аква (раньше тёплый розовый).
    static let appGlow = Color(hex: 0x85D0D1)
    /// Раньше розово-лиловый; по решению основательницы — без фиолетового и ярко-розового.
    static let appOrchid = Color(red: 0.086, green: 0.082, blue: 0.11)
    /// Акцент приложения — чёрный (фиолетовый убран).
    static let appViolet = Color(red: 0.086, green: 0.082, blue: 0.11)
    /// Светлая подложка: аква (раньше розовая).
    static let appBlush = Color(hex: 0xDDF1F1)
    static let appLavender = Color(red: 0.949, green: 0.949, blue: 0.957)
}

/// Шрифты приложения: заголовки и крупные числа — Playfair Display, остальной текст — Manrope (оба SIL OFL, с кириллицей).
/// Это переменные шрифты: толщина задаётся осью wght.
enum AppFont {
    static let titleFamily = "Playfair Display"
    static let bodyFamily = "Manrope"
    static let titleThreshold: CGFloat = 28

    static func weightValue(_ w: Font.Weight) -> CGFloat {
        switch w {
        case .ultraLight, .thin: return 200
        case .light: return 300
        case .medium: return 500
        case .semibold: return 600
        case .bold: return 700
        case .heavy: return 800
        case .black: return 900
        default: return 400
        }
    }

    /// Готовые шрифты: UIFontDescriptor с вариацией — дорогая операция, а Font.app вызывается в каждом body.
    private static var cache: [String: UIFont] = [:]
    private static let cacheLock = NSLock()

    static func uiFont(family: String, size: CGFloat, weight: Font.Weight) -> UIFont {
        let key = "\(family)|\(size)|\(weightValue(weight))"
        cacheLock.lock()
        if let cached = cache[key] { cacheLock.unlock(); return cached }
        cacheLock.unlock()
        let font = makeUIFont(family: family, size: size, weight: weight)
        cacheLock.lock()
        if cache.count > 400 { cache.removeAll() }
        cache[key] = font
        cacheLock.unlock()
        return font
    }

    private static func makeUIFont(family: String, size: CGFloat, weight: Font.Weight) -> UIFont {
        let wght: Int = 0x77676874
        let desc = UIFontDescriptor(fontAttributes: [.family: family])
            .addingAttributes([UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wght: weightValue(weight)]])
        return UIFont(descriptor: desc, size: size)
    }
}

extension Font {
    static func app(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let family = size >= AppFont.titleThreshold ? AppFont.titleFamily : AppFont.bodyFamily
        let ui = AppFont.uiFont(family: family, size: size, weight: weight)
        // Если шрифт по какой-то причине не загрузился, остаётся системный, а не пустой текст.
        guard ui.familyName == family else { return .system(size: size, weight: weight) }
        // Крупный шрифт из настроек iPhone (BUG-17). Рост ограничен: у плиток фиксированная высота,
        // без потолка AX-размеры ломают вёрстку. Крупные заголовки растут меньше.
        let cap = size >= 22 ? size * 1.3 : size * 1.5
        return Font(UIFontMetrics.default.scaledFont(for: ui, maximumPointSize: cap))
    }

    /// Один размер для нескольких подписей в ряд (сегменты переключателя): как `app`, но не крупнее,
    /// чем нужно, чтобы самая длинная подпись полужирным поместилась в `width`.
    static func appFitting(size: CGFloat, weight: Font.Weight, titles: [String], width: CGFloat) -> Font {
        let base = AppFont.uiFont(family: AppFont.bodyFamily, size: size, weight: .semibold)
        let scaled = UIFontMetrics.default.scaledFont(for: base, maximumPointSize: size * 1.5)
        let widest: CGFloat = titles.map { ($0 as NSString).size(withAttributes: [.font: scaled]).width }.max() ?? 0
        guard width > 0, widest > width else { return .app(size: size, weight: weight) }
        // Вниз до половины пункта: запас на округление и меньше разных шрифтов в памяти.
        let fitted: CGFloat = max((scaled.pointSize * width / widest * 2).rounded(.down) / 2, size * 0.6)
        let ui = AppFont.uiFont(family: AppFont.bodyFamily, size: fitted, weight: weight)
        guard ui.familyName == AppFont.bodyFamily else { return .system(size: fitted, weight: weight) }
        return Font(ui)
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            Color.appCanvas
            RadialGradient(
                colors: [Color.appGlow.opacity(0.12), .clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 300
            )
            RadialGradient(
                colors: [Color.appViolet.opacity(0.035), .clear],
                center: .bottomLeading,
                startRadius: 8,
                endRadius: 280
            )
        }
        .ignoresSafeArea()
    }
}

private struct AppCardModifier: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.appPaper.opacity(0.97))
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .stroke(.white.opacity(0.95), lineWidth: 1)
                    }
                    .shadow(color: Color.bloomShadow.opacity(0.045), radius: 14, y: 6)
            }
    }
}

extension View {
    func appCard(radius: CGFloat = 22) -> some View {
        modifier(AppCardModifier(radius: radius))
    }
}

struct BrandBar: View {
    var notificationAction: (() -> Void)?
    @State private var showsPro = false
    @Query private var products: [Product]

    private var hasAlerts: Bool {
        products.contains { $0.state.isActive && ($0.daysUntilExpiry.map { $0 <= 30 } ?? false) }
    }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
            }
            Spacer()
            Button {
                notificationAction?()
            } label: {
                Image(systemName: "bell")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(.regularMaterial, in: Circle())
                    .overlay(alignment: .topTrailing) {
                        if hasAlerts { Circle()
                            .fill(Color.appOrchid)
                            .frame(width: 7, height: 7)
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .offset(x: -1, y: 1) }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Напоминания"))
            Button { showsPro = true } label: {
                Text(L("М"))
                    .font(.app(size: 12, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .background(Color.appBlush, in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Профиль и Pro"))
        }
        .sheet(isPresented: $showsPro) { ProInfoView() }
        .foregroundStyle(Color.appInk)
        .frame(height: 36)
    }
}

struct AppHeader: View {
    let title: String
    let subtitle: String
    var addLabel = L("Добавить продукт")
    var addAction: (() -> Void)?
    var searchAction: (() -> Void)?
    var notificationAction: (() -> Void)?

    var body: some View {
        VStack(spacing: 17) {
            BrandBar(notificationAction: notificationAction)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.app(size: 36, weight: .bold))
                        .foregroundStyle(Color.appInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(subtitle)
                        .font(.app(size: 12, weight: .medium))
                        .foregroundStyle(Color.appSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if let searchAction {
                    Button(action: searchAction) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.appInk)
                            .frame(width: 40, height: 40)
                            .background(Color.appPaper, in: Circle())
                    }
                    .accessibilityLabel(L("Поиск средств"))
                }
                if let addAction {
                    Button(action: addAction) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Color.appInk, in: Circle())
                            .shadow(color: Color.bloomShadow.opacity(0.12), radius: 8, y: 4)
                    }
                    .accessibilityLabel(addLabel)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 17)
    }
}

struct AppPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Color.appInk, in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct AppSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(size: 12.5, weight: .semibold))
            .foregroundStyle(Color.appViolet)
            .frame(maxWidth: .infinity)
            .frame(height: 41)
            .background(Color.appLavender, in: Capsule())
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
