import XCTest

/// Основные сценарии на текущем интерфейсе (обновлено после BUG-18: старый тест искал экраны,
/// которых больше нет — «Моя полка», системные вкладки, «Выбрать позже»).
final class DouceurUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Добавление, «Изменить»

    @MainActor
    func testAddRequiresTypeThenSaveAndEdit() throws {
        let app = launch(["-ui-testing"])
        let plus = app.buttons["Добавить средство"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 30))
        plus.tap()

        // Без типа «Дальше» недоступна (BUG-05).
        let next = app.buttons["Дальше"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertFalse(next.isEnabled)
        XCTAssertTrue(app.staticTexts["Выберите тип"].exists)
        app.buttons["Сыворотка"].tap()
        XCTAssertTrue(next.isEnabled)
        next.tap()

        let name = app.textFields["Название"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Test Serum\n")
        let brand = app.textFields["Бренд"]
        brand.typeText("CeraVe")
        // Пока клавиатура открыта, кнопки сохранения нет — подсказки не перекрыты (BUG-03).
        XCTAssertFalse(app.buttons["Сохранить на полку"].exists)
        let suggestion = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH[c] 'CeraVe'")).firstMatch
        if !suggestion.waitForExistence(timeout: 8) {
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.lifetime = .keepAlways; add(shot)
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("uitest_brand.png"))
            XCTFail("Нет подсказки бренда")
        }
        suggestion.tap()
        let save = app.buttons["Сохранить на полку"]
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        save.tap()

        app.buttons["Полка"].firstMatch.tap()
        let all = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Все средства'")).firstMatch
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        all.tap()
        let card = app.staticTexts["Test Serum"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()

        // Карточка из вкладки: нижняя панель спрятана, кнопка «Использовала сегодня» видна (BUG-04).
        let used = app.buttons["Использовала сегодня"]
        XCTAssertTrue(used.waitForExistence(timeout: 5))
        XCTAssertTrue(used.isHittable)

        // «Изменить» (BUG-08).
        app.buttons["Ещё"].firstMatch.tap()
        app.buttons["Изменить"].tap()
        let editName = app.textFields["Название"]
        XCTAssertTrue(editName.waitForExistence(timeout: 5))
        editName.tap()
        editName.typeText(" 2")
        app.buttons["Сохранить"].tap()
        // Курсор может встать в середину слова — проверяем, что новое имя сохранилось и лист закрылся.
        let renamed = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Test' AND label CONTAINS '2'")).firstMatch
        let ok = renamed.waitForExistence(timeout: 5)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("uitest_edit.png"))
        XCTAssertTrue(ok)
    }

    // MARK: Нажатия рядом с аурой (BUG-01/02)

    @MainActor
    func testAvatarOpensProfileAndStatusSegmentsWork() throws {
        let app = launch(["-ui-testing", "-demo-data"])
        let avatar = app.buttons["Профиль"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 30))
        avatar.tap()
        XCTAssertTrue(app.staticTexts["Карточка и полка"].waitForExistence(timeout: 5))
        app.terminate()

        let card = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Sun Fluid SPF 50"])
        let new = card.buttons["Новое"]
        XCTAssertTrue(new.waitForExistence(timeout: 30))
        new.tap()
        XCTAssertTrue(card.staticTexts["Не вскрыта"].waitForExistence(timeout: 3))
    }

    // MARK: Закончилось → Обновить → Купила снова

    @MainActor
    func testFinishUndoAndBuyAgain() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Toner"])
        let finished = app.buttons["Закончилось"].firstMatch
        XCTAssertTrue(finished.waitForExistence(timeout: 30))
        finished.tap()
        XCTAssertTrue(app.staticTexts["Купить снова?"].waitForExistence(timeout: 3))

        // Отменить в течение 5 секунд.
        let undo = app.buttons["Отменить"]
        XCTAssertTrue(undo.waitForExistence(timeout: 2))
        undo.tap()
        XCTAssertTrue(app.staticTexts["Сколько осталось"].waitForExistence(timeout: 3))

        finished.tap()
        let buyAgain = app.buttons["Купила снова"]
        XCTAssertTrue(buyAgain.waitForExistence(timeout: 3))
        buyAgain.tap()
        let toShelf = app.buttons["На полку"]
        XCTAssertTrue(toShelf.waitForExistence(timeout: 3))
        toShelf.tap()
        XCTAssertFalse(app.staticTexts["Купить снова?"].waitForExistence(timeout: 2))
        // Снова на полке закрытой: «Купить снова?» и ползунок «Сколько осталось» исчезли.
        XCTAssertFalse(app.staticTexts["Сколько осталось"].exists)
    }

    // MARK: Любимое: «Нет на полке»

    @MainActor
    func testFavoritesShowGoneBlock() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-favorites"])
        XCTAssertTrue(app.staticTexts["Любимое"].firstMatch.waitForExistence(timeout: 30))
        let gone = app.staticTexts["Нет на полке"]
        for _ in 0..<4 where !gone.isHittable { app.swipeUp() }
        XCTAssertTrue(gone.exists)
        XCTAssertTrue(app.buttons["Купить снова?"].firstMatch.exists)
    }

    // MARK: Лимит бесплатной версии

    @MainActor
    func testFreeLimitShowsProSheet() throws {
        let app = launch(["-ui-testing", "-demo-data", "-free", "-screen", "add-serum"])
        let name = app.textFields["Название"]
        XCTAssertTrue(name.waitForExistence(timeout: 30))
        name.tap()
        name.typeText("Шестая сыворотка\n")
        // Фокус переходит на бренд — «Готово» на клавиатуре снимает его, появляется кнопка сохранения.
        app.textFields["Бренд"].typeText("\n")
        let save = app.buttons["Сохранить на полку"]
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        save.tap()
        XCTAssertTrue(app.buttons["Подробнее о Pro"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Не сейчас"].exists)
    }

    @MainActor
    private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = args
        app.launch()
        return app
    }
}
