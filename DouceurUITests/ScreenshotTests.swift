import XCTest

/// Снимает экраны реального приложения с демо-данными для макетов.
/// Папка вывода: переменная DOUCEUR_SHOTS_DIR или /tmp/douceur-shots.
final class ScreenshotTests: XCTestCase {
    private var variant: String { ProcessInfo.processInfo.environment["FONT_VARIANT"] ?? "" }
    private var outDir: String { (NSTemporaryDirectory() + "douceur-shots") + (variant.isEmpty ? "" : "-f\(variant)") }
    private var extraArgs: [String] { variant.isEmpty ? [] : ["-font-variant", variant] }

    @MainActor
    func testCaptureScreens() throws {
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-demo-data"] + extraArgs + ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Главная"].waitForExistence(timeout: 15))
        sleep(1)
        shot(app, "00-home")

        app.tabBars.buttons["Полка"].firstMatch.tap()
        _ = app.staticTexts["Моя полка"].waitForExistence(timeout: 5)
        shot(app, "01-shelf")

        tap(app.staticTexts["Уход для лица"])
        sleep(1)
        shot(app, "02-section")

        tap(app.staticTexts["Сыворотка"])
        sleep(1)
        shot(app, "03-list")

        tap(app.staticTexts["Noni Energy Ampoule"])
        sleep(1)
        shot(app, "04-card")

        let gift = app.buttons["Подарок от бренда"]
        if gift.waitForExistence(timeout: 3) {
            gift.tap()
            sleep(1)
            shot(app, "05-badge-popup")
            let cancel = app.buttons["Отмена"]
            if cancel.waitForExistence(timeout: 2) { cancel.tap() }
            sleep(1)
        }

        app.swipeUp()
        sleep(1)
        shot(app, "06-card-scrolled")
        app.swipeUp()
        sleep(1)
        shot(app, "07-card-bottom")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let best = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Лучшие средства'")).firstMatch
        if best.waitForExistence(timeout: 3) {
            best.tap()
            sleep(1)
            shot(app, "08-best")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        // «Бренды» ушли из панели: теперь это «Мои бренды» в профиле.
        app.buttons["Профиль"].firstMatch.tap()
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Мои бренды'")).firstMatch)
        sleep(1)
        shot(app, "09-brands")
        let search = app.textFields["Найти бренд"]
        if search.waitForExistence(timeout: 3) {
            search.tap()
            search.typeText("celimax")
            sleep(1)
            let item = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] 'celimax'")).firstMatch
            if item.waitForExistence(timeout: 3) {
                if app.keyboards.count > 0 { app.swipeDown() }
                item.tap()
                sleep(1)
                shot(app, "10-brand")
            }
        }

        app.tabBars.buttons["Любимое"].firstMatch.tap()
        sleep(1)
        shot(app, "11-favorites")

        app.tabBars.buttons["Полка"].firstMatch.tap()
        sleep(1)
        app.tabBars.buttons["Полка"].firstMatch.tap()
        sleep(1)
        app.tabBars.buttons["Полка"].firstMatch.tap()
        sleep(1)
        // Подборки: строка на полке, список и встроенная «Поездка».
        let collections = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Подборки'")).firstMatch
        if collections.waitForExistence(timeout: 3) {
            collections.tap()
            sleep(1)
            shot(app, "12-collections")
            let trip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Подборка Поездка'")).firstMatch
            if trip.waitForExistence(timeout: 3) {
                trip.tap()
                sleep(1)
                shot(app, "12-collection")
            }
            app.tabBars.buttons["Полка"].firstMatch.tap()
            sleep(1)
        }
        let profile = app.buttons["Профиль и Pro"]
        if profile.waitForExistence(timeout: 3) {
            profile.tap()
            sleep(1)
            shot(app, "14-pro")
            app.buttons["Понятно"].tap()
            sleep(1)
        }
        let add = app.buttons["Добавить средство"].firstMatch
        if add.waitForExistence(timeout: 3) {
            add.tap()
            sleep(1)
            shot(app, "13-create")
        }
    }

    @MainActor
    private func tap(_ element: XCUIElement) {
        if element.waitForExistence(timeout: 5) { element.tap() }
    }

    @MainActor
    private func shot(_ app: XCUIApplication, _ name: String) {
        let data = app.screenshot().pngRepresentation
        try? data.write(to: URL(fileURLWithPath: "\(outDir)/\(name).png"))
    }

    @MainActor
    func testCaptureCelebration() throws {
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-demo-data", "-demo-celebration"] + ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        _ = app.staticTexts["Главная"].waitForExistence(timeout: 15)
        sleep(2)
        shot(app, "15-celebration")
    }

    @MainActor
    func testCaptureEmptyHome() throws {
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"] + ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        _ = app.staticTexts["Ваша косметика — в одном месте"].waitForExistence(timeout: 15)
        sleep(1)
        shot(app, "16-empty-home")
    }

    @MainActor
    func testCaptureOnboarding() throws {
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-show-onboarding"] + ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        XCTAssertTrue(app.buttons["Дальше"].waitForExistence(timeout: 10))
        sleep(1)
        // Шесть экранов: на первых пяти «Дальше» и «Пропустить», на последнем «Начать» и «Посмотреть Pro».
        XCTAssertTrue(app.staticTexts["Вся косметика на одной полке"].exists)
        XCTAssertTrue(app.buttons["Пропустить"].exists)
        shot(app, "17-onboarding-1")
        app.buttons["Дальше"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["Знакомьтесь, это Спун"].exists)
        shot(app, "18-onboarding-2")
        app.buttons["Дальше"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["Вы добавляете, Douceur считает"].exists)
        shot(app, "19-onboarding-3")
        app.buttons["Дальше"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["Фото без фотосессии"].exists)
        shot(app, "20-onboarding-4")
        app.buttons["Дальше"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["Подборки на любой случай"].exists)
        shot(app, "21-onboarding-5")
        app.buttons["Дальше"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["Douceur Pro"].exists)
        shot(app, "22-onboarding-6")
        XCTAssertTrue(app.buttons["Начать"].exists)
        XCTAssertTrue(app.buttons["Посмотреть Pro"].exists)
        app.buttons["Начать"].tap()
        sleep(2)
        XCTAssertFalse(app.buttons["Начать"].exists)
    }
}
