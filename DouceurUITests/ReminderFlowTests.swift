import XCTest

/// Проверка напоминаний и стекла нижнего меню в симуляторе (снимки — в DOUCEUR_R6_DIR).
final class ReminderFlowTests: XCTestCase {
    private let out = NSTemporaryDirectory()

    private func save(_ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
    }

    @MainActor
    func testNotificationBannerOpensCard() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-demo-data", "-tab-shelf", "-debug-reminder-in", "45"] + ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.alerts.buttons.matching(NSPredicate(format: "label IN {'Разрешить', 'Allow'}")).firstMatch
        // Разрешение спрашивается один раз; уже выданное — алерта нет.
        if allow.waitForExistence(timeout: 25) {
            save("notif_permission")
            allow.tap()
        }
        sleep(2)
        XCUIDevice.shared.press(.home)
        // Ждём баннер на экране «Домой» и нажимаем прямо на него.
        let banner = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Advanced Snail 96'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 60))
        save("notif_banner")
        banner.tap()
        // Нажатие открывает карточку средства (у карточки своя кнопка «Использовала сегодня»).
        let used = XCUIApplication().buttons["Отметить сегодня"]
        XCTAssertTrue(used.waitForExistence(timeout: 10))
        XCTAssertTrue(XCUIApplication().staticTexts["Advanced Snail 96"].exists)
        save("notif_opened_card")
    }

    @MainActor
    func testTabLensAndDateEditor() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-demo-data"] + ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        let shelf = app.buttons["Полка"].firstMatch
        XCTAssertTrue(shelf.waitForExistence(timeout: 40))
        sleep(1)
        shelf.tap()
        usleep(150_000)
        save("tab_lens_moving")
        sleep(1)
        save("tab_lens_shelf")
        app.buttons["Любимое"].firstMatch.tap()
        sleep(1)
        save("tab_lens_favorites")
    }
}
