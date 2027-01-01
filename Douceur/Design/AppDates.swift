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
                .locale(AppLocale.current)
        ).capitalizingFirstLetter()
    }

    /// «Декабрь 2026» — без «г.», как в календаре.
    var monthTitle: String {
        let f = AppLocale.dateFormatter(ru: "LLLL yyyy", template: "LLLLyyyy")
        return f.string(from: self).capitalizingFirstLetter()
    }

    var shortDayTitle: String {
        formatted(
            .dateTime.day().month(.wide)
                .locale(AppLocale.current)
        )
    }
}

private extension String {
    func capitalizingFirstLetter() -> String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
