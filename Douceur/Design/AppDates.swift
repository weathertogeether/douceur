import Foundation

extension Date {
    var dayKey: Date {
        Calendar.current.startOfDay(for: self)
    }

    func isSameDay(as other: Date) -> Bool {
        Calendar.current.isDate(self, inSameDayAs: other)
    }

    var dayTitle: String {
        formatted(
            .dateTime.weekday(.wide).day().month(.wide)
                .locale(Locale(identifier: "ru_RU"))
        ).capitalizingFirstLetter()
    }

    /// «Декабрь 2026» — без «г.», как в календаре.
    var monthTitle: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "ru_RU"); f.dateFormat = "LLLL yyyy"
        return f.string(from: self).capitalizingFirstLetter()
    }

    var shortDayTitle: String {
        formatted(
            .dateTime.day().month(.wide)
                .locale(Locale(identifier: "ru_RU"))
        )
    }
}

private extension String {
    func capitalizingFirstLetter() -> String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
