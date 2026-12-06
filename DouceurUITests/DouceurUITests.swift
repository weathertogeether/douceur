import XCTest

/// Сквозной сценарий: добавление продукта, экран внимания, получение от бренда, поиск.
final class DouceurUITests: XCTestCase {

    @MainActor
    func testSmokeFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()

        // 1. Пустой экран внимания
        XCTAssertTrue(app.staticTexts["Всё под контролем"].waitForExistence(timeout: 10))
        takeScreenshot("01-attention-empty")

        // 2. Полка пуста
        app.tabBars.buttons["Полка"].tap()
        XCTAssertTrue(app.staticTexts["Полка пуста"].waitForExistence(timeout: 5))

        // 3. Добавление продукта
        app.buttons["Добавить продукт"].tap()
        let nameField = app.textFields["Название"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Cream Nivea")

        let brandField = app.textFields["Бренд"]
        brandField.tap()
        brandField.typeText("Nivea")

        // Форма длинная: листаем вниз до секции «Состояние»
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

        // 4. Продукт появился на полке
        XCTAssertTrue(app.staticTexts["Cream Nivea"].waitForExistence(timeout: 5))
        takeScreenshot("03-shelf-with-product")

        // 5. На экране внимания появилась секция ожидающих тестирования
        app.tabBars.buttons["Внимание"].tap()
        let awaitingHeader = app.staticTexts.element(
            matching: NSPredicate(format: "label CONTAINS[c] 'тестирования'")
        )
        XCTAssertTrue(awaitingHeader.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Cream Nivea"].exists)
        takeScreenshot("04-attention-awaiting")

        // 6. Получение от бренда с обязательствами
        app.tabBars.buttons["Бренды"].tap()
        app.buttons["Добавить получение"].tap()
        let brandNameField = app.textFields["Название бренда"]
        XCTAssertTrue(brandNameField.waitForExistence(timeout: 5))

        // Тумблер до появления клавиатуры
        let obligationSwitch = app.switches["Есть обязательства"]
        obligationSwitch.tap()
        if !waitForSwitchOn(obligationSwitch, timeout: 2) {
            obligationSwitch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            XCTAssertTrue(waitForSwitchOn(obligationSwitch, timeout: 3))
        }

        brandNameField.tap()
        brandNameField.typeText("Lumene")
        takeScreenshot("05-add-shipment")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts["Lumene"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["есть обязательства"].exists)
        takeScreenshot("06-shipments")

        // 7. Поиск «У меня уже есть такое?»
        app.tabBars.buttons["Полка"].tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("nivea")
        XCTAssertTrue(app.staticTexts["Cream Nivea"].waitForExistence(timeout: 5))
        takeScreenshot("07-search")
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
