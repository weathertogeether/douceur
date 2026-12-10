import XCTest

/// Сквозной сценарий: продукт, спокойный экран дня, заметка в календаре, бренд и поиск.
final class DouceurUITests: XCTestCase {

    @MainActor
    func testSmokeFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Сроки под контролем"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["На сегодня записей нет"].exists)
        takeScreenshot("01-today-empty")

        app.tabBars.buttons["Полка"].tap()
        XCTAssertTrue(app.staticTexts["Полка пуста"].waitForExistence(timeout: 5))

        app.buttons["Добавить продукт"].tap()
        let nameField = app.textFields["Название"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Cream Nivea")

        let brandField = app.textFields["Бренд"]
        brandField.tap()
        brandField.typeText("Nivea")

        let stateRow = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH 'Состояние,'"))
            .firstMatch
        for _ in 0..<4 where !stateRow.exists {
            app.swipeUp()
        }
        XCTAssertTrue(stateRow.waitForExistence(timeout: 5))
        stateRow.tap()
        var awaitingOption = app.buttons["Ждёт тестирования"]
        if !awaitingOption.waitForExistence(timeout: 3) {
            awaitingOption = app.staticTexts["Ждёт тестирования"]
        }
        XCTAssertTrue(awaitingOption.waitForExistence(timeout: 5))
        awaitingOption.tap()

        takeScreenshot("02-add-form")
        app.buttons["Сохранить"].tap()

        XCTAssertTrue(app.staticTexts["Cream Nivea"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Ждёт тестирования"].exists)
        takeScreenshot("03-shelf-with-product")

        app.buttons["Макияж"].tap()
        XCTAssertTrue(app.staticTexts["В этой категории пока пусто"].waitForExistence(timeout: 5))
        app.buttons["Уход"].tap()
        app.buttons["Тело"].tap()
        XCTAssertTrue(app.staticTexts["В этой категории пока пусто"].waitForExistence(timeout: 5))
        app.buttons["Лицо"].tap()
        app.buttons["Крем"].tap()
        XCTAssertTrue(app.staticTexts["Cream Nivea"].exists)

        app.tabBars.buttons["Сегодня"].tap()
        XCTAssertTrue(app.staticTexts["Сроки под контролем"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["На сегодня записей нет"].exists)
        takeScreenshot("04-today-calm")

        app.buttons["Добавить запись"].tap()
        let noteField = app.textFields["Заметка"]
        XCTAssertTrue(noteField.waitForExistence(timeout: 5))
        noteField.tap()
        noteField.typeText("Проверить крем")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts["Проверить крем"].waitForExistence(timeout: 5))
        takeScreenshot("05-today-note")

        app.buttons["Календарь"].tap()
        XCTAssertTrue(app.staticTexts["Проверить крем"].waitForExistence(timeout: 5))
        takeScreenshot("06-calendar-note")

        app.tabBars.buttons["Бренды"].tap()
        app.buttons["Добавить получение"].tap()
        let brandNameField = app.textFields["Название бренда"]
        XCTAssertTrue(brandNameField.waitForExistence(timeout: 5))

        let obligationSwitch = app.switches["Есть обязательства"]
        obligationSwitch.tap()
        if !waitForSwitchOn(obligationSwitch, timeout: 2) {
            obligationSwitch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            XCTAssertTrue(waitForSwitchOn(obligationSwitch, timeout: 3))
        }

        brandNameField.tap()
        brandNameField.typeText("Lumene")
        takeScreenshot("07-add-shipment")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts["Lumene"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["есть обязательства"].exists)
        takeScreenshot("08-shipments")

        app.tabBars.buttons["Полка"].tap()
        let searchField = app.textFields["Найти средство"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("nivea")
        XCTAssertTrue(app.staticTexts["Cream Nivea"].waitForExistence(timeout: 5))
        takeScreenshot("09-search")
    }

    @MainActor
    func testPersistentLaunch() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Сегодня"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func waitForSwitchOn(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == '1'"),
            object: element
        )
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    @MainActor
    private func takeScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
