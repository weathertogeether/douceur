import Foundation

func productCountTitle(_ count: Int) -> String {
    BloomFormat.counted(count, "средство|средства|средств")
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
