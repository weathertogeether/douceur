import Foundation
import Observation

/// Сегодняшний день, за которым следят экраны. Приложение могло пролежать в фоне за полночь:
/// без этого на главной оставалось вчерашнее число дней до срока (R18-17).
@Observable
final class DayClock {
    static let shared = DayClock()
    private(set) var today = Calendar.current.startOfDay(for: .now)

    @MainActor
    func refresh(now: Date = .now) {
        let day = Calendar.current.startOfDay(for: now)
        if day != today { today = day }
    }
}
