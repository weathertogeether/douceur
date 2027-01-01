import Foundation

func productCountTitle(_ count: Int) -> String {
    let lastTwo = count % 100
    let last = count % 10
    let word: String
    if (11...14).contains(lastTwo) {
        word = L("средств")
    } else if last == 1 {
        word = L("средство")
    } else if (2...4).contains(last) {
        word = L("средства")
    } else {
        word = L("средств")
    }
    return "\(count) \(word)"
}

func expiryCaption(_ days: Int) -> String {
    if days < 0 { return L("Срок уже прошёл") }
    if days == 0 { return L("Ближайший срок сегодня") }
    return L("Ближайший через \(days) дн.")
}


extension Date {
    /// «11 мая 2027» — всегда по-русски и везде одинаково (без «г.», QA M7).
    var ruLong: String { Date.ruLongFormatter.string(from: self) }

    private static let ruLongFormatter: DateFormatter = {
        let f = AppLocale.dateFormatter(ru: "d MMM yyyy", template: "dMMMyyyy")  // единый формат дат: «19 дек. 2026» (QA W8)
        return f
    }()
}
