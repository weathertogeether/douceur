import Foundation

/// Ключ перевода: русская фраза как в коде. Подстановки `\(x)` становятся `%@`,
/// поэтому переводчик может менять их порядок (`%2$@ … %1$@`).
struct LKey: ExpressibleByStringInterpolation {
    var key: String
    var args: [String]

    init(stringLiteral value: String) { key = value; args = [] }
    init(stringInterpolation i: Interpolation) {
        key = i.args.isEmpty ? i.raw : i.key
        args = i.args
    }

    struct Interpolation: StringInterpolationProtocol {
        var key = ""
        var raw = ""
        var args: [String] = []
        init(literalCapacity: Int, interpolationCount: Int) {}
        mutating func appendLiteral(_ literal: String) {
            raw += literal
            key += literal.replacingOccurrences(of: "%", with: "%%")
        }
        mutating func appendInterpolation<T>(_ value: T) {
            key += "%@"; args.append("\(value)")
        }
        mutating func appendInterpolation(_ value: Double, specifier: String) {
            key += "%@"; args.append(String(format: specifier, locale: AppLocale.current, value))
        }
        mutating func appendInterpolation(_ value: Int, specifier: String) {
            key += "%@"; args.append(String(format: specifier, locale: AppLocale.current, value))
        }
    }
}

/// Перевод фразы из кода. Нет перевода – остаётся русская фраза.
func L(_ k: LKey) -> String {
    // «Фраза##пометка» – пометка различает одинаковые русские слова с разным смыслом и не показывается.
    let fallback = k.key.components(separatedBy: "##").first ?? k.key
    let template = AppLocale.bundle.localizedString(forKey: k.key, value: fallback, table: nil)
    guard !k.args.isEmpty else { return template }
    return String(format: template, arguments: k.args)
}

/// Перевод фразы, которая пришла переменной (название типа, единица, сохранённая подпись).
/// Текст пользователя возвращается как есть.
func LD(_ text: String) -> String {
    guard !text.isEmpty else { return text }
    return AppLocale.bundle.localizedString(forKey: text, value: text, table: nil)
}

enum AppLocale {
    /// Языки, на которые приложение переведено. Русский – исходный.
    static let supported = ["ru", "en", "es", "de", "fr", "pt-BR", "it", "ko", "ja", "pl"]

    static let bundle: Bundle = .main

    /// Код языка, на котором сейчас показано приложение: «ru», «en», «pt»…
    static let language: String = {
        let id = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale(identifier: id).language.languageCode?.identifier ?? "en"
    }()

    static var isRussian: Bool { language == "ru" }

    /// Локаль для дат и чисел: язык приложения, регион пользователя, если язык совпал.
    static let current: Locale = {
        if Locale.current.language.languageCode?.identifier == language { return Locale.current }
        return Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
    }()

    /// «70%»; по-французски перед знаком процента неразрывный пробел.
    static func percent(_ n: Int) -> String { language == "fr" ? "\(n)\u{00A0}%" : "\(n)%" }

    /// Форма слова по числу. `forms` – формы через «|» в порядке языка:
    /// ru, pl – «один|несколько|много»; en, es, de, fr, it, pt – «один|много»; ja, ko – одна форма.
    static func plural(_ n: Int, _ forms: String) -> String {
        let f = forms.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard let last = f.last else { return forms }
        let a = abs(n), n10 = a % 10, n100 = a % 100
        let index: Int
        switch language {
        case "ru", "uk":
            index = (n10 == 1 && n100 != 11) ? 0 : ((2...4).contains(n10) && !(12...14).contains(n100)) ? 1 : 2
        case "pl":
            index = a == 1 ? 0 : ((2...4).contains(n10) && !(12...14).contains(n100)) ? 1 : 2
        case "ja", "ko", "zh", "tr", "kk":
            index = 0
        case "fr":
            index = a <= 1 ? 0 : 1
        default:
            index = a == 1 ? 0 : 1
        }
        return index < f.count ? f[index] : last
    }

    /// «3 средства»: число и слово. В японском и корейском счётное слово пишется слитно.
    static func counted(_ n: Int, _ forms: String) -> String {
        let word = plural(n, forms)
        return (language == "ja" || language == "ko") ? "\(n)\(word)" : "\(n) \(word)"
    }

    /// Короткие названия месяцев: по-русски – свои («янв»), в других языках – системные.
    static func monthsShort(ru: [String]) -> [String] {
        if isRussian { return ru }
        let f = DateFormatter(); f.locale = current
        return f.shortStandaloneMonthSymbols ?? ru
    }

    static func monthsFull(ru: [String]) -> [String] {
        if isRussian { return ru }
        let f = DateFormatter(); f.locale = current
        return f.standaloneMonthSymbols ?? ru
    }

    /// Дни недели с понедельника.
    static func weekdaysShort(ru: [String]) -> [String] {
        if isRussian { return ru }
        let f = DateFormatter(); f.locale = current
        guard let s = f.shortStandaloneWeekdaySymbols, s.count == 7 else { return ru }
        return Array(s[1...]) + [s[0]]
    }

    /// Дата по шаблону: по-русски – точный формат, как был, в других языках – привычный для языка.
    static func dateFormatter(ru format: String, template: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = current
        if isRussian { f.dateFormat = format } else { f.setLocalizedDateFormatFromTemplate(template) }
        return f
    }
}
