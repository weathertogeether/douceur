import XCTest
@testable import Douceur

/// Когда Спун сам предлагает включить напоминания, и сколько напоминаний ставится на одно средство.
@MainActor
final class ReminderPermissionTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 86_400

    private func offer(isPro: Bool = true, notDetermined: Bool = true, declinedDaysAgo: Double? = nil,
                       uiTesting: Bool = false) -> Bool {
        let last = declinedDaysAgo.map { now.addingTimeInterval(-$0 * day) }
        return ReminderPermissionPolicy.shouldOffer(isPro: isPro, notDetermined: notDetermined,
                                                    lastDeclined: last, now: now, uiTesting: uiTesting)
    }

    func testOffersWhenProAndNeverAsked() {
        XCTAssertTrue(offer())
    }

    func testNeverOffersWithoutProOrWhenSystemAlreadyAnswered() {
        XCTAssertFalse(offer(isPro: false))
        XCTAssertFalse(offer(notDetermined: false))
    }

    func testNeverOffersInUITests() {
        XCTAssertFalse(offer(uiTesting: true))
    }

    func testNotNowPausesForFourteenDays() {
        XCTAssertFalse(offer(declinedDaysAgo: 0))
        XCTAssertFalse(offer(declinedDaysAgo: 13.9))
        XCTAssertTrue(offer(declinedDaysAgo: 14))
        XCTAssertTrue(offer(declinedDaysAgo: 40))
    }

    func testDeclineDateInTheFutureDoesNotBlockForever() {
        XCTAssertTrue(offer(declinedDaysAgo: -3))
    }

    // MARK: Два напоминания на средство

    private func product(expiresInDays days: Int, lead: Int) -> Product {
        let product = Product(name: "Тест", brand: "")
        let start = Calendar.current.startOfDay(for: now)
        product.expiryDate = Calendar.current.date(byAdding: .day, value: days, to: start)
        product.reminderLeadDays = lead
        product.reminderHour = 10
        product.reminderAnchorAt = now
        return product
    }

    func testLeadReminderIsFollowedByExpiryDayReminder() {
        let item = product(expiresInDays: 60, lead: 30)
        XCTAssertTrue(item.isOnShelf)
        let dates = ExpiryReminders.fireDates(for: item, now: now)
        XCTAssertEqual(dates.count, 2)
        XCTAssertEqual(dates.first, ExpiryReminders.fireDate(for: item, now: now))
        if dates.count == 2, let expiry = item.effectiveExpiry {
            XCTAssertTrue(Calendar.current.isDate(dates[1], inSameDayAs: expiry))
            XCTAssertLessThan(dates[0], dates[1])
        }
    }

    func testExpiryDayOnlyGivesSingleReminder() {
        let item = product(expiresInDays: 60, lead: 0)
        XCTAssertTrue(item.isOnShelf)
        XCTAssertEqual(ExpiryReminders.fireDates(for: item, now: now).count, 1)
    }

    func testExpiredProductHasNoReminders() {
        let item = product(expiresInDays: -5, lead: 30)
        XCTAssertTrue(ExpiryReminders.fireDates(for: item, now: now).isEmpty)
    }
}
