import Foundation

func productCountTitle(_ count: Int) -> String {
    let lastTwo = count % 100
    let last = count % 10
    let word: String
    if (11...14).contains(lastTwo) {
        word = "средств"
    } else if last == 1 {
        word = "средство"
    } else if (2...4).contains(last) {
        word = "средства"
    } else {
        word = "средств"
    }
    return "\(count) \(word)"
}

func expiryCaption(_ days: Int) -> String {
    if days < 0 { return "Срок уже прошёл" }
    if days == 0 { return "Ближайший срок — сегодня" }
    return "Ближайший — через \(days) дн."
}


extension Date {
    /// «11 мая 2027» — всегда по-русски и везде одинаково (без «г.», QA M7).
    var ruLong: String { Date.ruLongFormatter.string(from: self) }

    private static let ruLongFormatter: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "ru_RU"); f.dateFormat = "d MMM yyyy"  // единый формат дат: «19 дек. 2026» (QA W8)
        return f
    }()
}
