import SwiftUI
import UIKit

// Тёмная тема 1.2 (20): «ночная лаванда» (решения основательницы по r18/r19).
// Тема следует системной настройке телефона. Все цвета — динамические: в светлой теме прежние значения.

enum DarkTheme {
    /// Главная кнопка и «+» ночью — «молоко 1»: не чисто белая, с каплей лаванды.
    static var actionHex: UInt32 { graphite ? 0xF1F1EF : 0xECE6F7 }
    /// Текст и значки на главной кнопке ночью.
    static var actionInkHex: UInt32 { graphite ? 0x141315 : 0x161321 }

    /// Лайм в обеих темах — «мягкий» (r19): «Срочно», «Использовала», Pro.
    static var limeHex: UInt32 { graphite ? 0x93E2BF : 0xE2F29A }
    static var limeTextHex: UInt32 { graphite ? 0x0F3324 : 0x2C3805 }

    /// Палитра «ночная лаванда» (B). Первый аргумент — прежний «графит», оставлен для истории значений.
    static func pick(_ graphiteHex: UInt32, _ lavender: UInt32) -> UInt32 {
        if soft { return mix(graphiteHex, lavender, 0.3) }
        return graphite ? graphiteHex : lavender
    }

    /// Примерка 2 (28.12): нейтральная тема с лёгкой каплей лаванды, аргумент `-dark-soft`.
    static let soft = ProcessInfo.processInfo.arguments.contains("-dark-soft")

    /// Смесь двух цветов по каналам: `t` = 0 даёт первый цвет, 1 — второй.
    private static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let x = Double((a >> shift) & 0xFF), y = Double((b >> shift) & 0xFF)
            return UInt32((x + (y - x) * t).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }

    /// Примерка нейтральной тёмной темы (28.12): пока только для снимков, аргументом `-dark-graphite`.
    /// В ней фон и карточки серые без лаванды, а лайм заменён мятой.
    /// 28.12: нейтральная тема включена по умолчанию; прежняя «ночная лаванда» осталась только для сравнения, `-dark-lavender`.
    static let graphite = !ProcessInfo.processInfo.arguments.contains("-dark-lavender") || soft
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

extension Color {
    /// Цвет, который сам переключается со светлой темы на тёмную.
    init(light: UInt32, dark: UInt32, darkOpacity: Double = 1) {
        self.init(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(hex: dark, alpha: darkOpacity)
                : UIColor(hex: light)
        })
    }

    /// Динамическая пара из готовых цветов.
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}

/// «Оформление» в настройках профиля (20.12): как в системе, светлая или тёмная.
/// Ставится на все окна приложения — корень, листы и окно плашки «Отменить».
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    static let key = "appearance"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: L("Как в системе")
        case .light: L("Светлая")
        case .dark: L("Тёмная")
        }
    }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    static var current: AppAppearance {
        AppAppearance(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system
    }

    /// Самый первый запуск: оформление светлое, дальше помним выбор. У тех, кто уже пользуется, ничего не меняем.
    static func setFirstLaunchDefault(_ defaults: UserDefaults = .standard) {
        guard defaults.string(forKey: key) == nil, !defaults.bool(forKey: "onboarding-seen") else { return }
        defaults.set(AppAppearance.light.rawValue, forKey: key)
    }

    @MainActor
    static func apply(_ appearance: AppAppearance = .current) {
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows { window.overrideUserInterfaceStyle = appearance.interfaceStyle }
        }
    }
}
