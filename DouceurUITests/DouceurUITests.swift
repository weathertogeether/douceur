import XCTest

final class DouceurUITests: XCTestCase {
    @MainActor
    func testProductBadgesMetricsAndRatingsFlow() throws {
        let app = launchForTesting()
        XCTAssertTrue(app.staticTexts["Сроки под контролем"].waitForExistence(timeout: 12))

        app.tabBars.buttons["Полка"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Моя полка"].waitForExistence(timeout: 5))
        app.buttons["Добавить продукт"].tap()

        let nameField = app.textFields["Название"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Test Serum")
        dismissKeyboard(in: app)

        app.buttons["Бренд"].tap()
        let brandSearch = app.textFields["Найти бренд"]
        XCTAssertTrue(brandSearch.waitForExistence(timeout: 5))
        brandSearch.tap()
        brandSearch.typeText("CeraVe")
        let brandOption = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] 'CeraVe'")).firstMatch
        XCTAssertTrue(brandOption.waitForExistence(timeout: 5))
        brandOption.tap()

        let categoryButton = app.buttons["Выбрать позже"]
        XCTAssertTrue(categoryButton.waitForExistence(timeout: 5))
        categoryButton.tap()
        app.buttons["Сыворотка"].tap()
        app.buttons["Сохранить"].tap()

        XCTAssertTrue(app.staticTexts["Уход для лица"].waitForExistence(timeout: 5))
        app.staticTexts["Уход для лица"].tap()
        XCTAssertTrue(app.staticTexts["Сыворотка"].waitForExistence(timeout: 5))
        app.staticTexts["Сыворотка"].tap()
        XCTAssertTrue(app.staticTexts["Test Serum"].waitForExistence(timeout: 5))
        app.staticTexts["Test Serum"].tap()

        XCTAssertTrue(app.staticTexts["CERAVE"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Новое"].exists)
        app.scrollViews.buttons["Любимое"].tap()
        XCTAssertTrue(waitForValue("Да", element: app.scrollViews.buttons["Любимое"]))

        app.buttons["Подарок от бренда"].tap()
        XCTAssertTrue(app.buttons["Поставить значок"].waitForExistence(timeout: 3))
        app.buttons["Поставить значок"].tap()
        XCTAssertTrue(waitForValue("Да", element: app.buttons["Подарок от бренда"]))
        app.buttons["Подарок от бренда"].tap()
        app.buttons["Снять значок"].tap()
        XCTAssertTrue(waitForValue("Нет", element: app.buttons["Подарок от бренда"]))

        app.buttons["Не вскрыто"].tap()
        app.buttons["Отметить вскрытие"].tap()
        XCTAssertTrue(app.buttons["Вскрыто"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Открыто"].exists)

        let paoStepper = app.steppers.matching(NSPredicate(format: "label BEGINSWITH 'После вскрытия:'")).firstMatch
        scrollToVisible(paoStepper, in: app)
        paoStepper.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertTrue(app.steppers["После вскрытия: 1 мес."].waitForExistence(timeout: 3))

        let hydration = app.buttons["Увлажнение: 4"]
        tapAfterScrolling(hydration, in: app)
        XCTAssertTrue(waitForValue("Выбрано", element: hydration))

        let customBadges = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Свои значки'")).firstMatch
        tapAfterScrolling(customBadges, in: app)
        app.buttons["Добавить значок · осталось 3"].tap()
        let badgeName = app.textFields["Название"]
        badgeName.tap()
        badgeName.typeText("В поездку")
        app.buttons["Добавить"].tap()
        XCTAssertTrue(app.switches["В поездку"].waitForExistence(timeout: 3))
        XCTAssertTrue(waitForSwitchOn(app.switches["В поездку"], timeout: 3))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let ratings = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Лучшие средства'")).firstMatch
        XCTAssertTrue(ratings.waitForExistence(timeout: 5))
        ratings.tap()
        XCTAssertTrue(app.staticTexts["Test Serum"].waitForExistence(timeout: 5))
        takeScreenshot("01-ratings")

        app.tabBars.buttons["Любимое"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Test Serum"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testBrandDirectoryCreationAndShipmentsFlow() throws {
        let app = launchForTesting()
        XCTAssertTrue(app.staticTexts["Сроки под контролем"].waitForExistence(timeout: 12))
        app.tabBars.buttons["Бренды"].firstMatch.tap()

        let search = app.textFields["Найти бренд"]
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap()
        search.typeText("CeraVe")
        XCTAssertTrue(app.staticTexts["CeraVe"].waitForExistence(timeout: 5))
        app.buttons["Очистить поиск бренда"].tap()

        app.buttons["Добавить бренд"].tap()
        let newBrand = app.textFields["Название бренда"]
        newBrand.tap()
        newBrand.typeText("My Test Brand")
        app.buttons["Добавить"].tap()

        search.tap()
        search.typeText("My Test Brand")
        dismissKeyboard(in: app)
        XCTAssertTrue(app.staticTexts["My Test Brand"].waitForExistence(timeout: 5))
        app.staticTexts["My Test Brand"].tap()

        let addProduct = app.buttons["Добавить средство бренда My Test Brand"]
        XCTAssertTrue(addProduct.waitForExistence(timeout: 5))
        addProduct.tap()
        XCTAssertTrue(app.staticTexts["My Test Brand"].waitForExistence(timeout: 3))
        let productName = app.textFields["Название"]
        productName.tap()
        productName.typeText("Brand Product")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts["Brand Product"].waitForExistence(timeout: 5))
        takeScreenshot("02-brand-products")

        app.buttons["Получения и сотрудничества"].tap()
        app.buttons["Добавить получение"].tap()
        let shipmentBrand = app.textFields["Название бренда"]
        XCTAssertTrue(shipmentBrand.waitForExistence(timeout: 5))
        shipmentBrand.tap()
        shipmentBrand.typeText("My Test Brand")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts["My Test Brand"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["подарок без обязательств"].exists)
    }

    @MainActor
    func testCalendarAndShelfShortcutFlow() throws {
        let app = launchForTesting()
        XCTAssertTrue(app.staticTexts["На сегодня записей нет"].waitForExistence(timeout: 12))
        app.buttons["Добавить запись"].tap()
        let noteField = app.textFields["Заметка"]
        noteField.tap()
        noteField.typeText("Проверить крем")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts["Проверить крем"].waitForExistence(timeout: 5))

        app.buttons["Календарь"].tap()
        XCTAssertTrue(app.staticTexts["Проверить крем"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Моя косметичка"].tap()
        XCTAssertTrue(app.staticTexts["Моя полка"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPersistentLaunch() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Главная"].waitForExistence(timeout: 12))
    }

    @MainActor
    private func launchForTesting() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        return app
    }

    @MainActor
    private func tapAfterScrolling(_ element: XCUIElement, in app: XCUIApplication) {
        scrollToVisible(element, in: app)
        XCTAssertTrue(element.isHittable)
        element.tap()
    }

    @MainActor
    private func scrollToVisible(_ element: XCUIElement, in app: XCUIApplication) {
        _ = element.waitForExistence(timeout: 5)
        for _ in 0..<8 where !element.isHittable {
            app.scrollViews.firstMatch.swipeUp()
        }
    }

    @MainActor
    private func dismissKeyboard(in app: XCUIApplication) {
        let returnButton = app.keyboards.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'return' OR label == 'Ввод' OR label == 'Готово'")).firstMatch
        if returnButton.exists {
            returnButton.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        }
    }

    @MainActor
    private func waitForValue(_ value: String, element: XCUIElement, timeout: TimeInterval = 3) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", value),
            object: element
        )
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    @MainActor
    private func waitForSwitchOn(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        waitForValue("1", element: element, timeout: timeout)
    }

    @MainActor
    private func takeScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
