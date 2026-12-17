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
    /// «11 мая 2027 г.» — всегда по-русски, независимо от языка системы.
    var ruLong: String {
        formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "ru_RU")))
    }
}
