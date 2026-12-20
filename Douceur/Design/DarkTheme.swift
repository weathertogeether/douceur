import SwiftUI
import UIKit

// Тёмная тема 1.2 (20): «ночная лаванда» (решения основательницы по r18/r19).
// Тема следует системной настройке телефона. Все цвета — динамические: в светлой теме прежние значения.

enum DarkTheme {
    /// Главная кнопка и «+» ночью — «молоко 1»: не чисто белая, с каплей лаванды.
    static let actionHex: UInt32 = 0xECE6F7
    /// Текст и значки на главной кнопке ночью.
    static let actionInkHex: UInt32 = 0x161321

    /// Лайм в обеих темах — «мягкий» (r19): «Срочно», «Использовала», Pro.
    static let limeHex: UInt32 = 0xE2F29A
    static let limeTextHex: UInt32 = 0x2C3805

    /// Палитра «ночная лаванда» (B). Первый аргумент — прежний «графит», оставлен для истории значений.
    static func pick(_ graphite: UInt32, _ lavender: UInt32) -> UInt32 { lavender }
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
        case .system: "Как в системе"
        case .light: "Светлая"
        case .dark: "Тёмная"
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

    @MainActor
    static func apply(_ appearance: AppAppearance = .current) {
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows { window.overrideUserInterfaceStyle = appearance.interfaceStyle }
        }
    }
}
