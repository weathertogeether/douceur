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

    var monthTitle: String {
        formatted(
            .dateTime.month(.wide).year()
                .locale(Locale(identifier: "ru_RU"))
        ).capitalizingFirstLetter()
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
