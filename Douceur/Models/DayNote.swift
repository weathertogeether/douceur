import Foundation
import SwiftData

@Model
final class DayNote {
    var day: Date = Date.now
    var text: String = ""
    var createdAt: Date = Date.now

    init(day: Date = .now, text: String = "") {
        self.day = day
        self.text = text
    }
}
