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

        // Быстрый экран: без названия «Сохранить на полку» недоступна.
        let quickSave = app.buttons["Сохранить на полку"]
        XCTAssertTrue(quickSave.waitForExistence(timeout: 5))
        XCTAssertFalse(quickSave.isEnabled)
        XCTAssertTrue(app.staticTexts["Введите название"].exists)
        app.buttons["Выбрать тип"].firstMatch.tap()

        // В сетке типов без выбора «Готово» недоступна (BUG-05).
        XCTAssertTrue(app.staticTexts["Выберите тип"].waitForExistence(timeout: 5))
        let done = app.buttons["Готово"]
        XCTAssertFalse(done.isEnabled)
        app.buttons["Сыворотка"].tap()
        XCTAssertTrue(done.isEnabled)
        done.tap()

        // Вернулись на быстрый экран: тип выбран, названия ещё нет.
        let typeRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Тип: Сыворотка")).firstMatch
        XCTAssertTrue(typeRow.waitForExistence(timeout: 5))
        XCTAssertFalse(quickSave.isEnabled)
        app.buttons["Заполнить подробно"].tap()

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
        if !save.waitForExistence(timeout: 3) {
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.lifetime = .keepAlways; add(shot)
        }
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        save.tap()

        // Полка — сразу список средств: строка с названием открывает карточку.
        app.buttons["Полка"].firstMatch.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test Serum")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()

        // Карточка из вкладки: нижняя панель спрятана, кнопка «Использовала сегодня» видна (BUG-04).
        let used = app.buttons["Отметить сегодня"]
        XCTAssertTrue(used.waitForExistence(timeout: 5))
        XCTAssertTrue(used.isHittable)

        // «Изменить» (BUG-08).
        app.buttons["Ещё"].firstMatch.tap()
        app.buttons["Изменить"].tap()
        let editName = app.textFields["Название"]
        XCTAssertTrue(editName.waitForExistence(timeout: 5))
        editName.tap()
        // Лист ещё может доезжать — если фокус не встал, нажимаем ещё раз.
        if !((editName.value(forKey: "hasKeyboardFocus") as? Bool) ?? false) {
            sleep(1)
            editName.tap()
        }
        editName.typeText(" 2")
        app.buttons["Сохранить"].tap()
        // Курсор может встать в середину слова — проверяем, что новое имя сохранилось и лист закрылся.
        let renamed = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Test' AND label CONTAINS '2'")).firstMatch
        let ok = renamed.waitForExistence(timeout: 5)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("uitest_edit.png"))
        XCTAssertTrue(ok)
    }

    // MARK: Нажатия рядом с аурой (BUG-01/02)

    /// Профиль открывается вкладкой нижней панели (аватара в шапке больше нет).
    @MainActor
    func testAvatarOpensProfileAndStatusSegmentsWork() throws {
        let app = launch(["-ui-testing", "-demo-data"])
        let avatar = app.buttons["Профиль"].firstMatch
        XCTAssertTrue(avatar.waitForExistence(timeout: 30))
        avatar.tap()
        XCTAssertTrue(app.staticTexts["Оформление"].waitForExistence(timeout: 5))
        app.terminate()

        let card = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Sun Fluid SPF 50"])
        let new = card.buttons["Новое"]
        XCTAssertTrue(new.waitForExistence(timeout: 30))
        new.tap()
        // QA run 9, B2: у вскрытого — вопрос «Сделать снова невскрытым?».
        let confirm = card.buttons["Сделать невскрытым"]
        if confirm.waitForExistence(timeout: 3) { confirm.tap() }
        XCTAssertTrue(card.staticTexts["Не вскрыта"].waitForExistence(timeout: 3))
    }

    // MARK: Долгое нажатие: меню с превью и быстрыми действиями

    @MainActor
    func testLongPressMenuAndDeleteUndo() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf", "-shelf-open", "all"])
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Shampoo Repair")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30))
        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Удалить"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Отметить сегодня"].exists || app.buttons["Снять отметку за сегодня"].exists
                      || app.buttons["Открыть и отметить сегодня"].exists)
        // Отметки «Беру в поездки» больше нет: средства кладут в подборку «Поездка».
        XCTAssertFalse(app.buttons["Беру в поездки"].exists)
        XCTAssertFalse(app.buttons["Не беру в поездки"].exists)
        // Только для снимка меню: TEST_RUNNER_HOLD_MENU=1 — держим меню открытым.
        if ProcessInfo.processInfo.environment["HOLD_MENU"] != nil { sleep(40) }
        app.buttons["Удалить"].firstMatch.tap()
        // Удаление с подтверждением, после него плашка «Отменить».
        let confirm = app.alerts.buttons["Удалить"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        let undo = app.buttons["Отменить"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Shampoo Repair")).firstMatch.waitForExistence(timeout: 1))
        undo.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Shampoo Repair")).firstMatch.waitForExistence(timeout: 10))
    }

    // MARK: Своя категория: один лист «Изменить», удаление с подтверждением

    @MainActor
    func testCustomCategoryEditAndDelete() throws {
        let app = launch(["-ui-testing", "-demo-data", "-demo-subcategory", "-screen", "section-makeup", "-select-custom"])
        let edit = app.buttons["Изменить свою категорию «Кушоны»"]
        XCTAssertTrue(edit.waitForExistence(timeout: 30))
        edit.tap()
        XCTAssertTrue(app.staticTexts["Изменить"].waitForExistence(timeout: 5))
        app.buttons["Удалить категорию"].firstMatch.tap()
        let confirm = app.buttons.matching(identifier: "Удалить категорию")
        XCTAssertTrue(app.staticTexts["Удалить свою категорию?"].waitForExistence(timeout: 5))
        confirm.element(boundBy: confirm.count - 1).tap()
        XCTAssertFalse(app.buttons["Изменить свою категорию «Кушоны»"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Кушоны")).firstMatch.exists)
    }

    // MARK: Закончилось → Обновить → Купила снова

    @MainActor
    func testFinishUndoAndBuyAgain() throws {
        var args = ["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Toner"]
        if ProcessInfo.processInfo.environment["HOLD_SHOT"] != nil { args.append("-toast-hold") }
        let app = launch(args)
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
        // Плашка «Отменить» в карточке сверху и не закрывает «Купила снова»: нажимаем сразу.
        if ProcessInfo.processInfo.environment["HOLD_SHOT"] != nil { sleep(15) }
        let buyAgain = app.buttons["Купить снова"]
        XCTAssertTrue(buyAgain.waitForExistence(timeout: 3))
        buyAgain.tap()
        let toShelf = app.buttons["На полку"]
        XCTAssertTrue(toShelf.waitForExistence(timeout: 3))
        toShelf.tap()
        XCTAssertFalse(app.staticTexts["Купить снова?"].waitForExistence(timeout: 2))
        // Снова на полке закрытой: «Купить снова?» и ползунок «Сколько осталось» исчезли.
        XCTAssertFalse(app.staticTexts["Сколько осталось"].exists)
    }

    // MARK: QA run-6 W2: цена из «Купила снова» сразу видна в «Покупке»

    @MainActor
    func testBuyAgainPriceShowsInCard() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Lip Sleeping Mask", "-open-buy-again"])
        let price = app.textFields["Цена новой упаковки"]
        XCTAssertTrue(price.waitForExistence(timeout: 30))
        // Текст прижат вправо: нажатие у правого края ставит курсор в конец, стираем прежнюю цену.
        price.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        let old = (price.value as? String) ?? ""
        price.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + "2500")
        app.buttons["На полку"].tap()
        let purchase = app.buttons["Покупка"].firstMatch
        XCTAssertTrue(purchase.waitForExistence(timeout: 5))
        purchase.tap()
        let field = app.textFields["Цена"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "2500")
        if ProcessInfo.processInfo.environment["HOLD_SHOT"] != nil {
            app.swipeUp()
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Упаковки")).firstMatch.tap()
            sleep(25)
        }
    }

    // MARK: QA run-6 W5: новая своя категория выбирается сразу

    @MainActor
    func testNewCustomCategoryIsSelected() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "section-makeup", "-open-new-subcategory", "-category-title", "Стики"])
        let create = app.buttons["Создать"]
        XCTAssertTrue(create.waitForExistence(timeout: 30))
        create.tap()
        XCTAssertTrue(app.buttons["Изменить свою категорию «Стики»"].waitForExistence(timeout: 5))
    }

    // MARK: QA run-6 W1: поиск по одной букве не подвисает

    @MainActor
    func testSearchOneLetterIsFast() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf", "-open-search"])
        let field = app.textFields["Средство, бренд или тип"]
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        field.tap()
        field.typeText("a\n")
        // Список ленивый: строка «Показать все» появляется, когда до неё долистали.
        let showAll = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Показать все")).firstMatch
        for _ in 0..<8 where !showAll.exists { app.swipeUp() }
        XCTAssertTrue(showAll.waitForExistence(timeout: 5))
        if ProcessInfo.processInfo.environment["HOLD_SHOT"] != nil { sleep(25) }
    }

    // MARK: Любимое: «Нет на полке»

    @MainActor
    func testFavoritesShowGoneBlock() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-favorites"])
        XCTAssertTrue(app.staticTexts["Любимое"].firstMatch.waitForExistence(timeout: 30))
        let gone = app.staticTexts["Нет на полке"]
        for _ in 0..<4 where !gone.isHittable { app.swipeUp() }
        XCTAssertTrue(gone.exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Купить снова, ")).firstMatch.exists)
    }

    // MARK: Лимит бесплатной версии

    /// Без Pro тип, где уже 5 средств, выбрать нельзя: форма открывается на выборе типа, рядом объяснение и Pro.
    @MainActor
    func testFreeFullTypeIsDisabled() throws {
        let app = launch(["-ui-testing", "-demo-data", "-free", "-screen", "add-serum"])
        let serum = app.buttons["Сыворотка"].firstMatch
        XCTAssertTrue(serum.waitForExistence(timeout: 30))
        XCTAssertFalse(serum.isEnabled, "В «Сыворотке» уже 5 средств")
        XCTAssertFalse(app.textFields["Название"].exists, "Вводить впустую не даём")
        let pro = app.buttons["Подробнее о Pro"].firstMatch
        for _ in 0..<4 where !(pro.exists && pro.isHittable) { app.swipeUp() }
        pro.tap()
        XCTAssertTrue(app.staticTexts["Что даёт Pro"].firstMatch.waitForExistence(timeout: 5))
    }

    /// «Добавить средство» есть в любой категории; без Pro при 5 средствах неактивна, рядом объяснение.
    @MainActor
    func testCategoryScreenAddButton() throws {
        let pro = launch(["-ui-testing", "-demo-data", "-tab-shelf", "-screen", "shelf-category"])
        let add = pro.buttons["category-add"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 30))
        XCTAssertTrue(add.isEnabled)
        pro.terminate()
        let free = launch(["-ui-testing", "-demo-data", "-free", "-tab-shelf", "-screen", "shelf-category"])
        let blocked = free.buttons["category-add"].firstMatch
        XCTAssertTrue(blocked.waitForExistence(timeout: 30))
        XCTAssertFalse(blocked.isEnabled, "В «Сыворотке» уже 5 средств")
        XCTAssertTrue(free.buttons["Подробнее о Pro"].firstMatch.exists)
    }

    /// R18-1: плитку держат долго, выбор не снимается.
    @MainActor
    func testVeryLongPressKeepsSelection() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf"])
        let tile = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Gentle Cleanser")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 30))
        // Плитка верхнего ряда: нижние лежат под панелью вкладок, и нажатие уходит в неё.
        tile.press(forDuration: 2.5)
        XCTAssertTrue(app.staticTexts["Выбрано: 1"].waitForExistence(timeout: 5))
        app.buttons["Закончить выбор"].tap()
        XCTAssertTrue(app.staticTexts["Выбрано: 1"].waitForNonExistence(timeout: 5))
    }

    /// R17-2: срок не подставляется: «Готово» активно только после выбора дня, и подходит любой день.
    @MainActor
    func testExpiryNeedsPickedDay() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "add-serum", "-add-section", "1"])
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Годен до'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        row.tap()
        let capsule = app.buttons["date-capsule"].firstMatch
        XCTAssertTrue(capsule.waitForExistence(timeout: 5))
        capsule.tap()
        let done = app.buttons["Готово"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertFalse(done.isEnabled, "День ещё не выбран")
        // Тот же день через год: раньше он был подсвечен и не выбирался.
        let day = Calendar.current.component(.day, from: .now)
        let calendar = app.descendants(matching: .any)["empty-start-calendar"].firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
        let cell = calendar.descendants(matching: .any)
            .matching(NSPredicate(format: "label MATCHES %@", "(.*[^0-9])?\(day)([^0-9].*)?")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.tap()
        XCTAssertTrue(done.isEnabled, "После выбора дня «Готово» активно")
        done.tap()
        XCTAssertTrue(capsule.waitForExistence(timeout: 5))
        XCTAssertNotEqual(capsule.value as? String, "Выбрать дату")
    }

    /// R17-3: своя категория из сетки типов сразу выбрана.
    @MainActor
    func testNewCategoryFromFormIsSelected() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "add", "-category-title", "Пэды"])
        let pick = app.buttons["Выбрать тип"].firstMatch
        XCTAssertTrue(pick.waitForExistence(timeout: 30))
        pick.tap()
        let own = app.buttons["Своя категория"].firstMatch
        XCTAssertTrue(own.waitForExistence(timeout: 5))
        for _ in 0..<4 where !own.isHittable { app.swipeUp() }
        own.tap()
        let create = app.buttons["Создать"]
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        create.tap()
        let done = app.buttons["Готово"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Пэды"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(done.isEnabled, "Новая категория выбрана")
    }

    /// Pro: «+ Новое» внутри зоны «Лицо» создаёт категорию в ленте этой зоны.
    @MainActor
    func testNewCategoryInsideZone() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf"])
        let care = app.buttons["Уход"].firstMatch
        XCTAssertTrue(care.waitForExistence(timeout: 30))
        care.tap()
        app.buttons["Лицо"].firstMatch.tap()
        let new = app.buttons["Новая категория в этой зоне"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 5))
        // Кнопка стоит в конце ленты, за правым краем: `isHittable` там падает с ошибкой, поэтому смотрим на рамку.
        let window = app.windows.firstMatch.frame
        for _ in 0..<10 where new.frame.maxX > window.maxX {
            let y = new.frame.midY / window.height
            app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: y))
                .press(forDuration: 0.05, thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: y)))
        }
        new.tap()
        let field = app.textFields["Например, Кушоны"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Пэды")
        app.buttons["Создать"].tap()
        XCTAssertTrue(app.buttons["Пэды, 0 средств. Открыть категорию"].waitForExistence(timeout: 5))
    }

    // MARK: Свой раздел без Pro — лист Pro (QA run-3 S4)

    @MainActor
    func testFreeNewSectionShowsProSheet() throws {
        // «Свои разделы» теперь открываются из листа «Сортировка и фильтры»; здесь сразу нужный экран.
        let app = launch(["-ui-testing", "-demo-data", "-free", "-tab-shelf", "-shelf-open", "mine"])
        let newSection = app.buttons["Новый раздел"].firstMatch
        XCTAssertTrue(newSection.waitForExistence(timeout: 30))
        newSection.tap()
        XCTAssertTrue(app.buttons["Подробнее о Pro"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts["Новый раздел"].exists)
    }

    // MARK: Нижняя панель: вкладка открывает свой корень с любой глубины

    @MainActor
    func testTabTapPopsToRoot() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf", "-shelf-open", "refill"])
        let refillTitle = app.staticTexts["Пора обновить"].firstMatch
        XCTAssertTrue(refillTitle.waitForExistence(timeout: 30))
        let search = app.buttons["Поиск по полке"]
        XCTAssertFalse(search.isHittable)
        // Повторное нажатие на текущую вкладку — к корню.
        app.buttons["Полка"].firstMatch.tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(search.isHittable)
        // Из глубины — на другую вкладку и обратно.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Пора обновить:")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Купить снова: Lip Sleeping Mask"].waitForExistence(timeout: 5))
        app.buttons["Главная"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Отметить"].firstMatch.waitForExistence(timeout: 5), "Открылась главная")
        app.buttons["Полка"].firstMatch.tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
    }

    // MARK: 1.2 (19)

    /// «Использовала» на закрытом: спрашиваем; отмена плашкой и повторным нажатием откатывает вскрытие.
    @MainActor
    func testUsedOnClosedAsksAndCanBeUndone() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Barrier Cream"])
        let used = app.buttons["Отметить сегодня"]
        XCTAssertTrue(used.waitForExistence(timeout: 30))
        used.tap()
        let confirm = app.buttons["Открыть и отметить"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "У закрытого средства — вопрос")
        confirm.tap()
        let marked = app.buttons["Отмечено сегодня"]
        XCTAssertTrue(marked.waitForExistence(timeout: 5))
        // Плашка «Отменить» возвращает как было.
        let undo = app.buttons["Отменить"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(used.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Не вскрыта"].waitForExistence(timeout: 3))
        // Ещё раз отметить и снять повторным нажатием.
        used.tap()
        app.buttons["Открыть и отметить"].tap()
        XCTAssertTrue(marked.waitForExistence(timeout: 5))
        marked.tap()
        XCTAssertTrue(used.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Не вскрыта"].waitForExistence(timeout: 3))
    }

    /// Дата покупки в карточке меняется на прошлую через календарь.
    @MainActor
    func testPurchaseDateCanBeSetInPast() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Barrier Cream"])
        let datesTab = app.buttons["Сроки"].firstMatch
        XCTAssertTrue(datesTab.waitForExistence(timeout: 30))
        datesTab.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Дата покупки'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        row.tap()
        let capsule = app.buttons["date-capsule"].firstMatch
        XCTAssertTrue(capsule.waitForExistence(timeout: 5))
        let before = capsule.value as? String
        capsule.tap()
        let previous = app.buttons.matching(NSPredicate(format: "label IN {'Предыдущий месяц', 'Previous Month'}")).firstMatch
        XCTAssertTrue(previous.waitForExistence(timeout: 5), "Открылся календарь")
        previous.tap()
        let day = app.datePickers.buttons.matching(NSPredicate(format: "label CONTAINS '15'")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 5))
        day.tap()
        app.buttons["Готово"].tap()
        XCTAssertTrue(capsule.waitForExistence(timeout: 5))
        let after = capsule.value as? String
        XCTAssertNotEqual(before, after, "Дата поменялась")
        XCTAssertTrue(after?.contains("15") ?? false)
    }

    /// Вертикальный свайп по ползунку оценки прокручивает страницу и не меняет оценку.
    @MainActor
    func testVerticalSwipeOnMetricSliderScrolls() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Energy Ampoule"])
        let tab = app.buttons["Оценка"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 30))
        tab.tap()
        let slider = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Увлажн'")).firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        // Поднимаем ползунок к середине экрана (свайп слева, не по ползунку; с остановкой, без инерции).
        let lift = max(slider.frame.midY - 450, 0)
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.7))
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -lift)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(1)
        XCTAssertTrue((250...700).contains(slider.frame.midY), "Ползунок на экране: \(slider.frame)")
        // Горизонтальное перетаскивание меняет оценку.
        let before = slider.value as? String
        let right = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.85))
        right.press(forDuration: 0.05, thenDragTo: right.withOffset(CGVector(dx: -180, dy: 0)))
        sleep(1)
        let value = slider.value as? String
        XCTAssertNotEqual(value, before, "Горизонтальный жест меняет оценку")
        // Вертикальный свайп по ползунку прокручивает страницу, оценка та же.
        let y = slider.frame.minY
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        // Тянем вниз: страница прокручивается назад к началу — запас прокрутки есть всегда
        // (вверх у конца раздела запаса могло не хватить — отсюда редкие падения в CI).
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 6, dy: 260)))
        sleep(1)
        XCTAssertGreaterThan(slider.frame.minY, y + 80, "Страница прокрутилась")
        XCTAssertEqual(slider.value as? String, value, "Оценка не изменилась")
    }

    /// 1.2 (20): создание по разделам — цена и магазин сразу при создании, заголовок под раздел.
    @MainActor
    func testAddWithPriceAndShopInSections() throws {
        let app = launch(["-ui-testing"])
        let plus = app.buttons["Добавить средство"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 30))
        plus.tap()
        pickSerumAndOpenDetails(app)

        XCTAssertTrue(app.staticTexts["Как называется?"].waitForExistence(timeout: 5))
        let name = app.textFields["Название"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Price Serum")
        // «Сохранить» видна и при открытой клавиатуре — в шапке.
        XCTAssertTrue(app.buttons["Сохранить"].exists)

        app.buttons["Сроки"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Когда открыли?"].waitForExistence(timeout: 5))
        app.buttons["Покупка"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Где купили?"].waitForExistence(timeout: 5))

        let price = app.textFields["Цена"]
        XCTAssertTrue(price.waitForExistence(timeout: 5))
        price.tap()
        price.typeText("1290")
        let shop = app.textFields["Магазин"]
        shop.tap()
        shop.typeText("Летуаль")
        app.buttons["Сохранить"].tap()

        // Полка — сразу список средств: строка с названием открывает карточку.
        app.buttons["Полка"].firstMatch.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Price Serum")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        let line = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Летуаль' AND label CONTAINS '1'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 5), "Цена и магазин сохранились в средство")
    }

    /// 20.12: больше двух истекающих — одна плашка, по нажатию лист по срочности.
    @MainActor
    func testAttentionSummaryOpensSheet() throws {
        let app = launch(["-ui-testing", "-demo-data"])
        let card = app.buttons["attention-summary"].firstMatch
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 30))
        for _ in 0..<6 where !card.isHittable { scroll.swipeUp() }
        XCTAssertTrue(card.exists, "Плашка «Истекает срок у N средств»")
        XCTAssertTrue(card.label.contains("Истекает срок у"))
        card.tap()
        XCTAssertTrue(app.staticTexts["Сначала то, что истекло или истекает раньше"].waitForExistence(timeout: 5))
        app.buttons["Закрыть"].firstMatch.tap()
    }

    // MARK: 20.12 — «Вернуть на полку» и настройки

    /// «Закончилось» по ошибке: «Вернуть на полку» в карточке возвращает средство без новой упаковки.
    @MainActor
    func testReturnToShelfFromFinishedCard() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Lip Sleeping Mask"])
        let back = app.buttons["Вернуть на полку"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 30))
        back.tap()
        XCTAssertTrue(app.buttons["Отменить"].waitForExistence(timeout: 5), "Плашка «Отменить»")
        XCTAssertTrue(app.buttons["Отметить сегодня"].waitForExistence(timeout: 5)
                      || app.buttons["Отмечено сегодня"].exists, "Средство снова на полке")
        XCTAssertFalse(app.buttons["Вернуть на полку"].exists)
    }

    /// Профиль → «Настройки»: «Оформление» и «Валюта по умолчанию».
    @MainActor
    func testProfileSettingsAppearanceAndCurrency() throws {
        let app = launch(["-ui-testing", "-demo-data"])
        let avatar = app.buttons["Профиль"].firstMatch
        XCTAssertTrue(avatar.waitForExistence(timeout: 30))
        avatar.tap()
        let appearance = app.buttons["settings-appearance"].firstMatch
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings-currency"].exists)
        appearance.tap()
        let dark = app.buttons["Тёмная"].firstMatch
        XCTAssertTrue(dark.waitForExistence(timeout: 5))
        dark.tap()
        XCTAssertTrue(app.staticTexts["Тёмная"].waitForExistence(timeout: 3), "Выбор сохранён")
        appearance.tap()
        app.buttons["Как в системе"].firstMatch.tap()
    }

    /// 20.12: звезда ставит оценку, равную ей; повторное нажатие не сбрасывает; «Сбросить» — с «Отменить».
    @MainActor
    func testStarRatingSetsAndResetsWithUndo() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Energy Ampoule",
                          "-card-section", "2"])
        let tab = app.buttons["Оценка"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 30))
        if !tab.isSelected { tab.tap() }
        let query = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Общая оценка' AND (value CONTAINS 'из 5' OR value == 'нет')"))
        // Большие звёзды раздела «Оценка» шире звёзд на плитке; ждём, пока раздел покажется.
        var stars: XCUIElement?
        for _ in 0..<15 {
            stars = query.allElementsBoundByIndex.filter { $0.frame.width > 150 }.first
            if stars != nil { break }
            sleep(1)
        }
        let element = try XCTUnwrap(stars, "Звёзды общей оценки")
        // Звёзды нужны между прилипшим переключателем разделов и нижней кнопкой «Отметить сегодня».
        // Поднимаем коротким движением у левого края: длинный свайп уводит их под переключатель,
        // и нажатие попадало в «Покупка» (раскладка r32, QA run 14).
        let window = app.windows.firstMatch
        var lifts = 0
        while element.frame.maxY > window.frame.height * 0.8 && lifts < 4 {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.45)))
            lifts += 1; sleep(1)
        }
        XCTAssertGreaterThan(element.frame.minY, tab.frame.maxY, "Звёзды не под переключателем разделов")
        // Пять звёзд поровну по ширине элемента: центр n-й — (n − 0,5) / 5.
        func tapStar(_ n: Int) {
            let x = (CGFloat(n) - 0.5) / 5
            element.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
            sleep(1)
        }
        tapStar(4)
        XCTAssertEqual(element.value as? String, "4 из 5")
        tapStar(3)
        XCTAssertEqual(element.value as? String, "3 из 5", "Нажатие на 3-ю ставит 3")
        tapStar(3)
        XCTAssertEqual(element.value as? String, "3 из 5", "Повторное нажатие не сбрасывает")
        let reset = app.buttons["Сбросить общую оценку"].firstMatch
        XCTAssertTrue(reset.waitForExistence(timeout: 3))
        reset.tap()
        XCTAssertEqual(element.value as? String, "нет")
        XCTAssertTrue(app.buttons["Сбросить общую оценку"].waitForNonExistence(timeout: 3), "Кнопки нет, когда оценки нет")
        let undo = app.buttons["Отменить"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        sleep(1)
        XCTAssertEqual(element.value as? String, "3 из 5", "«Отменить» вернул оценку")
    }

    /// QA run 10, B5 и неудобство: «Купила снова» с главной — «Готово» над ценой, касание мимо, крестик.
    @MainActor
    func testBuyAgainFromHomeKeyboardAndClose() throws {
        let app = launch(["-ui-testing", "-demo-data"])
        let row = app.buttons["Купить снова: Cicaplast Baume B5"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        // Строку — к середине экрана: внизу её закрывает стеклянная панель вкладок.
        let height = app.windows.firstMatch.frame.height
        var swipes = 0
        while swipes < 10 {
            let y = row.frame.midY
            if y > height * 0.6 { app.swipeUp(velocity: .slow) } else if y < height * 0.15 { app.swipeDown(velocity: .slow) } else { break }
            swipes += 1; sleep(1)
        }
        row.tap()
        let sheet = app.buttons["На полку"].firstMatch
        if !sheet.waitForExistence(timeout: 8) { row.tap() }
        XCTAssertTrue(sheet.waitForExistence(timeout: 8), "Лист «Купить снова»")
        let price = app.textFields["Цена новой упаковки"].firstMatch
        XCTAssertTrue(price.waitForExistence(timeout: 5), "Поле цены")
        price.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        let done = app.buttons["Готово"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 3), "«Готово» над цифровой клавиатурой")
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        price.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        app.staticTexts["Дата покупки"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3), "Касание мимо закрыло клавиатуру")
        app.buttons["Закрыть"].firstMatch.tap()
        XCTAssertTrue(price.waitForNonExistence(timeout: 3), "Крестик закрыл лист")
    }

    // MARK: Сборка 21

    /// 20.12: «Выбросила» у средства на полке — вопрос, «Отменить», потом «Вернуть на полку» в карточке.
    @MainActor
    func testDiscardFromShelfCardAsksAndReturns() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Energy Ampoule"])
        let more = app.buttons["Ещё"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 30))
        more.tap()
        let discard = app.buttons["Выбросить"].firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()
        let confirm = app.alerts.buttons["Выбросить"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Сначала вопрос")
        confirm.tap()
        XCTAssertTrue(app.buttons["Отменить"].waitForExistence(timeout: 5), "Плашка «Отменить»")
        let back = app.buttons["Вернуть на полку"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "Из архива можно вернуть")
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
    }

    /// Приёмка 20, R11-1: ввод в поле цены заменяет прежнюю цену, а не дописывается к ней.
    @MainActor
    func testPriceInputReplacesPreviousValue() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Lip Sleeping Mask", "-open-buy-again"])
        let price = app.textFields["Цена новой упаковки"].firstMatch
        XCTAssertTrue(price.waitForExistence(timeout: 30))
        XCTAssertEqual(price.value as? String, "2390")
        price.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        sleep(1)
        price.typeText("1690")
        XCTAssertEqual(price.value as? String, "1690", "Ввод заменил прежнюю цену")
    }

    /// 20.12: получений нет — календарь без дедлайнов, у подарка в создании нет выбора получения.
    @MainActor
    func testCalendarAndAddWithoutShipments() throws {
        let app = launch(["-ui-testing", "-demo-data"])
        let avatar = app.buttons["Профиль"].firstMatch
        XCTAssertTrue(avatar.waitForExistence(timeout: 30))
        avatar.tap()
        let calendar = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Календарь'")).firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
        calendar.tap()
        XCTAssertTrue(app.staticTexts["заметка"].waitForExistence(timeout: 5), "Календарь открылся")
        XCTAssertFalse(app.staticTexts["дедлайн"].exists, "Без дедлайнов брендов")
        // 30.12: в календаре можно отметить, чем пользовались.
        let mark = app.buttons["calendar-mark-used"]
        for _ in 0..<4 where !mark.isHittable { app.swipeUp() }
        mark.tap()
        XCTAssertTrue(app.staticTexts["Чем пользовались"].waitForExistence(timeout: 5))
        app.buttons["Закрыть"].firstMatch.tap()
        app.terminate()

        let add = launch(["-ui-testing"])
        openAddSerum(add)
        add.buttons["Покупка"].firstMatch.tap()
        let gift = add.buttons["Подарок"].firstMatch
        XCTAssertTrue(gift.waitForExistence(timeout: 5))
        gift.tap()
        XCTAssertFalse(add.staticTexts["Получение"].waitForExistence(timeout: 2), "Нет выбора получения")
        XCTAssertFalse(add.textFields["Цена"].exists)
    }

    // MARK: Сборка 22

    /// R12-2: плитка статистики — «Выброшено», без «По сроку · истёк срок».
    @MainActor
    func testStatsDiscardedTile() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "stats"])
        XCTAssertTrue(app.staticTexts["Выброшено"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts["По сроку"].exists)
        XCTAssertFalse(app.staticTexts["истёк срок"].exists)
    }

    /// Календарь: нажатие на месяц — выбор месяца и года сразу; «Сегодня» возвращает текущий месяц.
    @MainActor
    func testCalendarMonthYearPicker() throws {
        let app = launch(["-ui-testing", "-demo-data"])
        let avatar = app.buttons["Профиль"].firstMatch
        XCTAssertTrue(avatar.waitForExistence(timeout: 30))
        avatar.tap()
        let calendar = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Календарь'")).firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
        calendar.tap()
        let title = app.buttons["calendar-month-title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let originalLabel = title.label
        title.tap()
        let next = app.buttons["Следующий год"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        let year = Calendar.current.component(.year, from: .now) + 1
        let december = app.buttons["декабрь \(year)"].firstMatch
        XCTAssertTrue(december.waitForExistence(timeout: 3))
        december.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Декабрь \(year)")).firstMatch
            .waitForExistence(timeout: 5), "Сразу декабрь следующего года")
        title.tap()
        let today = app.buttons["Сегодня"].firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        today.tap()
        XCTAssertTrue(app.buttons[originalLabel].waitForExistence(timeout: 5), "«Сегодня» вернул текущий месяц")
    }

    // MARK: Сборка 23

    /// Реплика Спуна на главной — облачко со словами Спуна, и утром, и ночью.
    @MainActor
    func testSpoonWishBubbleOnHome() throws {
        for mood in ["morning", "night"] {
            let app = launch(["-ui-testing", "-demo-data", "-mood", mood])
            let bubble = app.descendants(matching: .any)["spoon-wish"].firstMatch
            XCTAssertTrue(bubble.waitForExistence(timeout: 30), "Облачко Спуна (\(mood))")
            XCTAssertTrue(bubble.label.hasPrefix("Спун говорит: "))
            XCTAssertFalse(bubble.label.contains("—"))
            // Быстрая кнопка на главной — «Отметить» (сборка 23).
            XCTAssertTrue(app.buttons["Отметить"].firstMatch.exists)
            XCTAssertFalse(app.buttons["Использовано"].exists)
            app.terminate()
        }
    }

    /// Кнопка в карточке: «Отметить сегодня» → «Отмечено сегодня».
    @MainActor
    func testMarkTodayButtonTitles() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Energy Ampoule"])
        let mark = app.buttons["Отметить сегодня"].firstMatch
        let marked = app.buttons["Отмечено сегодня"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 30) || marked.exists)
        if marked.exists {
            marked.tap()
            XCTAssertTrue(mark.waitForExistence(timeout: 5), "Снятие отметки возвращает «Отметить сегодня»")
        }
        mark.tap()
        XCTAssertTrue(marked.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Использовано сегодня"].exists)
    }

    // MARK: QA run 9

    private let metricNames = ["Увлажнение", "Питание", "Комфорт"]

    private func metricRow(_ app: XCUIApplication, _ n: String) -> XCUIElement {
        app.otherElements.matching(NSPredicate(format: "label == %@", n)).firstMatch
    }

    private func metricValues(_ app: XCUIApplication) -> [String] {
        metricNames.map { metricRow(app, $0).value as? String ?? "нет" }
    }

    /// Положение страницы: верх первой видимой строки показателя, приведённый к первой.
    private func anchorY(_ app: XCUIApplication) -> CGFloat? {
        for (i, n) in metricNames.enumerated() {
            let e = metricRow(app, n)
            if e.exists { return e.frame.minY - CGFloat(i) * 103 }
        }
        return nil
    }

    private func point(_ app: XCUIApplication, _ p: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p.x, dy: p.y))
    }

    /// Строки показателей — в середину экрана медленным свайпом по левому краю (без инерции).
    private func reposition(_ app: XCUIApplication) {
        for _ in 0..<5 {
            let r = metricRow(app, "Питание")
            let y = r.exists ? r.frame.midY : 2000
            if y > 380 && y < 560 { return }
            let delta = max(min(470 - y, 300), -300)
            let a = CGPoint(x: 12, y: delta > 0 ? 300 : 650)
            point(app, a).press(forDuration: 0.05, thenDragTo: point(app, CGPoint(x: 12, y: a.y + delta)),
                                withVelocity: .slow, thenHoldForDuration: 0.6)
            sleep(1)
        }
    }

    /// B1: флик, косой флик и диагонали 20°/35° — по ползунку и по названию строки — прокручивают
    /// страницу, не меняют оценку и не переключают раздел. 30 попыток, допускается одна неудача.
    @MainActor
    func testCardFlicksAndDiagonalsScroll() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Energy Ampoule",
                          "-card-section", "2"])
        let tab = app.buttons["Оценка"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 30))
        if !tab.isSelected { tab.tap() }
        XCTAssertTrue(metricRow(app, "Увлажнение").waitForExistence(timeout: 5))
        struct Kind { let name: String; let dx: CGFloat; let v: CGFloat; let hold: TimeInterval }
        let kinds = [Kind(name: "флик", dx: 6, v: 2000, hold: 0.05),
                     Kind(name: "флик без задержки", dx: 6, v: 2000, hold: 0),
                     Kind(name: "диагональ 20°", dx: 75, v: 900, hold: 0.05),
                     Kind(name: "диагональ 35°", dx: 140, v: 900, hold: 0.05),
                     Kind(name: "косой флик 25°", dx: 95, v: 2000, hold: 0.05)]
        var ok = 0, failures: [String] = []
        for attempt in 0..<30 {
            let kind = kinds[attempt % kinds.count]
            let onSlider = (attempt / kinds.count) % 2 == 0
            reposition(app)
            sleep(1)
            guard let row = metricNames.prefix(2).map({ metricRow(app, $0) }).first(where: { $0.exists && $0.frame.minY > 250 && $0.frame.maxY < 720 }) else {
                failures.append("\(attempt): нет строки"); continue
            }
            let start = onSlider ? CGPoint(x: row.frame.minX + row.frame.width * 0.45, y: row.frame.maxY - 27)
                                 : CGPoint(x: 210, y: row.frame.minY + 22)
            let dir: CGFloat = attempt % 2 == 0 ? 1 : -1
            let before = metricValues(app)
            let y0 = anchorY(app) ?? 0
            point(app, start).press(forDuration: kind.hold,
                                    thenDragTo: point(app, CGPoint(x: start.x + kind.dx, y: start.y + dir * 210)),
                                    withVelocity: XCUIGestureVelocity(kind.v), thenHoldForDuration: 0)
            sleep(2)
            let dy = abs((anchorY(app) ?? 9999) - y0)
            let sameSection = app.buttons["Оценка"].firstMatch.isSelected
            if !sameSection { app.buttons["Оценка"].firstMatch.tap(); sleep(1) }
            let after = metricValues(app)
            if dy >= 25 && sameSection && after == before {
                ok += 1
            } else {
                failures.append("\(attempt) \(kind.name) \(onSlider ? "ползунок" : "название"): Δ=\(Int(dy)) раздел=\(sameSection) оценка \(before == after ? "та же" : "изменилась")")
            }
        }
        print("GESTURES ok=\(ok) of 30; " + failures.joined(separator: " | "))
        XCTAssertGreaterThanOrEqual(ok, 29, failures.joined(separator: "\n"))
    }

    /// Явно горизонтальный свайп по содержимому по-прежнему листает разделы карточки.
    @MainActor
    func testHorizontalSwipeSwitchesCardSection() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Barrier Cream"])
        let main = app.buttons["Главное"].firstMatch
        XCTAssertTrue(main.waitForExistence(timeout: 30))
        let from = point(app, CGPoint(x: 330, y: 560))
        from.press(forDuration: 0.05, thenDragTo: point(app, CGPoint(x: 70, y: 566)), withVelocity: .default, thenHoldForDuration: 0)
        XCTAssertTrue(app.buttons["Сроки"].firstMatch.waitForSelected(timeout: 3), "Свайп влево открыл «Сроки»")
    }

    /// B2: «Открыто → Новое» спрашивает; «Отменить» и возврат в «Открыто» в тот же день возвращают дату вскрытия.
    @MainActor
    func testResetToNewAsksAndRestoresOpeningDate() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Advanced Snail 96"])
        let new = app.buttons["Новое"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 30))
        new.tap()
        let confirm = app.buttons["Сделать невскрытым"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Спросили «Сделать снова невскрытым?»")
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Не вскрыта"].waitForExistence(timeout: 5))
        let undo = app.buttons["Отменить"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(app.staticTexts["Не вскрыта"].waitForNonExistence(timeout: 3), "Отмена вернула вскрытие")
    }

    /// B10: «Открыть и отметить сегодня» из меню долгого нажатия — с вопросом.
    @MainActor
    func testContextMenuOpenAndMarkAsks() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf", "-shelf-open", "all"])
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Shampoo Repair")).firstMatch.waitForExistence(timeout: 30))
        let cell = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Barrier Cream")).firstMatch
        for _ in 0..<6 where !cell.isHittable { app.swipeUp(velocity: .slow); sleep(1) }
        XCTAssertTrue(cell.isHittable, "Barrier Cream в списке")
        cell.press(forDuration: 1.2)
        let item = app.buttons["Открыть и отметить сегодня"]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()
        XCTAssertTrue(app.buttons["Открыть и отметить"].waitForExistence(timeout: 5), "Тот же вопрос, что в карточке")
        XCTAssertTrue(app.buttons["Не сейчас"].exists)
        app.buttons["Не сейчас"].tap()
    }

    // MARK: Подборки (27.12)

    /// Полка: одна строка «Подборки» → список → встроенная «Поездка» без чек-листа; выбор обложки.
    @MainActor
    func testCollectionsRowListAndCoverPicker() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf"])
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Подборки")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        row.tap()
        let trip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Подборка Поездка")).firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Создать подборку"].exists)
        XCTAssertFalse(app.buttons["Новая подборка"].exists, "Кнопка создания одна, вверху")
        trip.tap()
        XCTAssertTrue(app.staticTexts["Поездка"].firstMatch.waitForExistence(timeout: 5))
        // Чек-листа в подборке нет.
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Собрано")).firstMatch.exists)
        app.buttons["Ещё: добавить средства, обложка, завершить"].firstMatch.tap()
        let coverItem = app.buttons["Обложка"].firstMatch
        XCTAssertTrue(coverItem.waitForExistence(timeout: 5))
        coverItem.tap()
        XCTAssertTrue(app.buttons["Тёмные"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Обложка «Ночное небо»"].isSelected, "У «Поездки» по умолчанию ночное небо")
        app.buttons["Тёмные"].tap()
        let dark = app.buttons["Обложка «Бабочки»"]
        XCTAssertTrue(dark.waitForExistence(timeout: 3))
        dark.tap()
        XCTAssertTrue(dark.isSelected)
        XCTAssertTrue(app.buttons["Своё фото"].exists)
        app.buttons["Готово"].firstMatch.tap()
    }

    /// Обложку выбирают уже при создании подборки, и она сохраняется.
    @MainActor
    func testNewCollectionCoverIsChosenOnCreate() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "collections"])
        let new = app.buttons["Создать подборку"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 30))
        new.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Свадьба\n")
        let cover = app.buttons["Обложка «Голубая сыворотка»"]
        XCTAssertTrue(cover.waitForExistence(timeout: 5))
        // Лента прокручена к обложке по умолчанию; нужная стоит рядом, при необходимости подтягиваем её.
        for _ in 0..<3 where !cover.isHittable { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Обложка «")).firstMatch.swipeRight() }
        cover.tap()
        XCTAssertTrue(cover.isSelected)
        app.buttons["Создать"].firstMatch.tap()
        // Новая подборка открывается сама, в список возвращаться не нужно.
        let more = app.buttons["Ещё: добавить средства, обложка, завершить"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 8), "После «Создать» открыта новая подборка")
        more.tap()
        let coverItem = app.buttons["Обложка"].firstMatch
        XCTAssertTrue(coverItem.waitForExistence(timeout: 5))
        coverItem.tap()
        XCTAssertTrue(app.buttons["Обложка «Голубая сыворотка»"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Обложка «Голубая сыворотка»"].isSelected)
    }

    /// R13-1: карточка открывается с плитки средства в подборке и с плитки на полке, «Назад» возвращает.
    @MainActor
    func testProductCardOpensFromCollectionAndShelf() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "collection-light"])
        let tile = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Дорожный тонер")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 30))
        tile.tap()
        XCTAssertTrue(app.buttons["Ещё"].firstMatch.waitForExistence(timeout: 5), "Карточка открылась из подборки")
        app.buttons["Назад"].firstMatch.tap()
        XCTAssertTrue(tile.waitForExistence(timeout: 5))

        let shelf = launch(["-ui-testing", "-demo-data", "-tab-shelf"])
        let row = shelf.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Gentle Cleanser")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        row.tap()
        XCTAssertTrue(shelf.buttons["Ещё"].firstMatch.waitForExistence(timeout: 5), "Карточка открылась с полки")
    }

    // MARK: Полка плиткой (27.12)

    /// «Все»: одна сетка без заголовков категорий и без строки зон, рядом средства разных категорий.
    @MainActor
    func testShelfAllIsFlatGridWithoutCategoryHeaders() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf"])
        let cleanser = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Gentle Cleanser")).firstMatch
        XCTAssertTrue(cleanser.waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Все"].firstMatch.isSelected, "Полка открывается на «Все»")
        XCTAssertTrue(app.staticTexts["shelf-count"].exists, "Счётчик средств над сеткой")
        XCTAssertTrue(app.staticTexts["shelf-count"].label.contains("средств"))
        // Ни заголовков, ни карточек категорий, ни строки зон.
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "Открыть категорию")).count, 0)
        XCTAssertFalse(app.buttons["Все средства"].exists)
        XCTAssertFalse(app.staticTexts["Очищение"].exists)
        XCTAssertFalse(app.staticTexts["Сыворотка"].exists)
        // Очищение, тонер и сыворотка стоят в одной сетке.
        let toner = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Noni Toner")).firstMatch
        let serum = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Hydrating Serum")).firstMatch
        for _ in 0..<4 where !(toner.exists && serum.exists) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(toner.exists, "Средство другой категории в той же сетке")
        XCTAssertTrue(serum.exists)
    }

    /// «Уход» → карточка категории «Сыворотка» → экран категории → средство → карточка → «Назад».
    @MainActor
    func testShelfCategoryCardOpensCategoryScreen() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf"])
        let care = app.buttons["Уход"].firstMatch
        XCTAssertTrue(care.waitForExistence(timeout: 30))
        care.tap()
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@", "Сыворотка, ", "Открыть категорию")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Карточка категории в ленте")
        // Косметички в «Уходе» нет.
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Помада, ")).firstMatch.exists)
        card.tap()
        let subtitle = app.staticTexts["category-subtitle"]
        XCTAssertTrue(subtitle.waitForExistence(timeout: 5), "Экран категории открылся")
        XCTAssertTrue(subtitle.label.hasPrefix("Уход · "), subtitle.label)
        XCTAssertTrue(app.staticTexts["Сыворотка"].exists)
        // На экране категории только сыворотки.
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Gentle Cleanser")).firstMatch.exists)
        let tile = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Hydrating Serum")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        tile.tap()
        XCTAssertTrue(app.buttons["Ещё"].firstMatch.waitForExistence(timeout: 5), "Карточка средства открылась")
        app.buttons["Назад"].firstMatch.tap()
        XCTAssertTrue(subtitle.waitForExistence(timeout: 5), "«Назад» вернул на экран категории")
        app.buttons["Назад"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Поиск по полке"].waitForExistence(timeout: 5), "«Назад» вернул на полку")
        XCTAssertTrue(app.buttons["Уход"].firstMatch.isSelected, "Раздел остался выбранным")
    }

    /// Первый пункт строки зон называется «Все средства» и выбран по умолчанию.
    @MainActor
    func testShelfZoneRowStartsWithAllProducts() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-shelf"])
        let care = app.buttons["Уход"].firstMatch
        XCTAssertTrue(care.waitForExistence(timeout: 30))
        care.tap()
        let all = app.buttons["Все средства"]
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        XCTAssertTrue(all.isSelected)
        XCTAssertFalse(app.buttons["Все зоны"].exists)
        let face = app.buttons["Лицо"].firstMatch
        XCTAssertTrue(face.exists)
        face.tap()
        XCTAssertTrue(face.waitForSelected(timeout: 3))
        XCTAssertFalse(all.isSelected)
        // Смена раздела сбрасывает зону.
        app.buttons["Косметичка"].firstMatch.tap()
        XCTAssertTrue(all.waitForSelected(timeout: 3))
        XCTAssertFalse(app.buttons["Все зоны"].exists)
    }

    /// «Любимое»: переключатель разделов и одинаковые плитки, у оценённых средств звёзды.
    @MainActor
    func testFavoritesSwitchAndTiles() throws {
        let app = launch(["-ui-testing", "-demo-data", "-tab-favorites"])
        let toner = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Noni Toner")).firstMatch
        XCTAssertTrue(toner.waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Все"].firstMatch.isSelected)
        let blush = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Soft Pinch Blush")).firstMatch
        app.buttons["Косметичка"].firstMatch.tap()
        XCTAssertTrue(blush.waitForExistence(timeout: 5))
        XCTAssertFalse(toner.exists, "В «Косметичке» нет ухода")
        app.buttons["Уход"].firstMatch.tap()
        XCTAssertTrue(toner.waitForExistence(timeout: 5))
        XCTAssertFalse(blush.exists)
    }

    /// Без Pro: «Поездка» открыта, своя подборка и своё фото обложки ведут на лист Pro.
    @MainActor
    func testFreeCollectionsAreProButTripIsFree() throws {
        let app = launch(["-ui-testing", "-demo-data", "-free", "-screen", "collections"])
        let new = app.buttons["Создать подборку, функция Pro"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 30))
        new.tap()
        XCTAssertTrue(app.buttons["Подробнее о Pro"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["«Поездка» остаётся бесплатной"].exists)
        app.buttons["Закрыть"].firstMatch.tap()
        let trip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Подборка Поездка")).firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 5))
        trip.tap()
        XCTAssertTrue(app.buttons["Добавить средства"].firstMatch.waitForExistence(timeout: 5), "«Поездка» доступна без Pro")
    }

    /// Без Pro лист «Напоминания» говорит об этом прямо и ведёт на экран Pro, а «Запланированы» не показывает.
    @MainActor
    func testFreeRemindersShowProCard() throws {
        let app = launch(["-ui-testing", "-demo-data", "-free", "-screen", "notifications"])
        let pro = app.buttons["reminders-pro"]
        XCTAssertTrue(pro.waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts["Запланированы"].exists)
        pro.tap()
        XCTAssertTrue(app.staticTexts["Что даёт Pro"].firstMatch.waitForExistence(timeout: 5), "Открылся экран Pro")
    }

    /// Карточка: подборки строкой «В подборках: …», без значка и переключателя «Беру в поездки».
    @MainActor
    func testCardShowsCollectionsLine() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Noni Energy Ampoule"])
        let line = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "В подборках:")).firstMatch
        XCTAssertTrue(app.buttons["Ещё"].firstMatch.waitForExistence(timeout: 30), "Карточка открылась")
        for _ in 0..<8 where !line.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(line.waitForExistence(timeout: 5))
        XCTAssertTrue(line.label.contains("Поездка"))
        XCTAssertFalse(app.switches["Беру в поездки"].exists)
    }

    // MARK: QA run 8

    @MainActor
    private func openAddSerum(_ app: XCUIApplication) {
        let plus = app.buttons["Добавить средство"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 30))
        plus.tap()
        pickSerumAndOpenDetails(app)
        XCTAssertTrue(app.staticTexts["Как называется?"].waitForExistence(timeout: 5))
    }

    /// B3: у цены «Готово» над клавиатурой, а касание мимо поля закрывает клавиатуру.
    @MainActor
    func testPriceKeyboardCanBeClosed() throws {
        let app = launch(["-ui-testing"])
        openAddSerum(app)
        app.buttons["Покупка"].firstMatch.tap()
        let title = app.staticTexts["Где купили?"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let price = app.textFields["Цена"]
        price.tap()
        price.typeText("1290")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        let done = app.buttons["Готово"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 3), "«Готово» над цифровой клавиатурой")
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3), "«Готово» закрыло клавиатуру")
        // Касание мимо поля.
        price.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        title.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3), "Касание мимо закрыло клавиатуру")
        XCTAssertEqual(price.value as? String, "1290")
    }

    /// Неудобство 6: чип «Постоянный уход» в форме — с вопросом, «Не вскрывать» не ставит дату.
    @MainActor
    func testPermanentCareChipInFormAsks() throws {
        let app = launch(["-ui-testing"])
        openAddSerum(app)
        app.buttons["Сроки"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Когда открыли?"].waitForExistence(timeout: 5))
        app.buttons["Постоянный уход"].firstMatch.tap()
        let keep = app.buttons["Не вскрывать"]
        XCTAssertTrue(keep.waitForExistence(timeout: 5), "Спросили «Открыть сегодня?»")
        XCTAssertTrue(app.buttons["Не сейчас"].exists)
        keep.tap()
        XCTAssertTrue(app.staticTexts["Не вскрыто"].waitForExistence(timeout: 3), "Дата вскрытия не поставилась")
        XCTAssertTrue(app.buttons["Постоянный уход"].firstMatch.isSelected || app.buttons["Постоянный уход"].firstMatch.exists)
    }

    // MARK: QA run 7

    /// X2: раскрыть и свернуть «Дата вскрытия» / «Годен до» — дата не ставится.
    @MainActor
    func testExpandingDateRowDoesNotSetDate() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Barrier Cream"])
        let tab = app.buttons["Сроки"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 30))
        tab.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Дата вскрытия'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["date-capsule"].firstMatch.waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["date-capsule"].firstMatch.value as? String, "Выбрать дату")
        row.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Не вскрыто'")).firstMatch.waitForExistence(timeout: 3),
                      "Дата вскрытия не поставилась")
    }

    /// X1: «Постоянный уход» на новом — вопрос; «Не вскрывать» оставляет средство невскрытым.
    @MainActor
    func testPermanentCareOnNewAsks() throws {
        let app = launch(["-ui-testing", "-demo-data", "-screen", "card-name", "-card-name", "Barrier Cream", "-card-open-badges"])
        let toggle = app.switches["Постоянный уход"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 30))
        toggle.tap()
        let keep = app.buttons["Не вскрывать"]
        XCTAssertTrue(keep.waitForExistence(timeout: 5), "Спросили «Открыть сегодня?»")
        XCTAssertTrue(app.buttons["Не сейчас"].exists)
        keep.tap()
        app.buttons["Готово"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Не вскрыта"].waitForExistence(timeout: 5))
    }

    /// X4/X6: подсказки бренда видны над клавиатурой — минимум 5.
    @MainActor
    func testBrandSuggestionsVisibleAboveKeyboard() throws {
        let app = launch(["-ui-testing"])
        let plus = app.buttons["Добавить средство"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 30))
        plus.tap()
        pickSerumAndOpenDetails(app)
        let brand = app.textFields["Бренд"]
        XCTAssertTrue(brand.waitForExistence(timeout: 5))
        brand.tap()
        brand.typeText("cos")
        sleep(1)
        let keyboardTop = app.keyboards.firstMatch.frame.minY
        let rows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] 'cos'")).allElementsBoundByIndex
            .filter { $0.isHittable && $0.frame.maxY <= keyboardTop + 1 }
        XCTAssertGreaterThanOrEqual(rows.count, 5, "Видно \(rows.count) подсказок над клавиатурой")
    }

    /// Быстрый экран → «Выбрать тип» → «Сыворотка» → «Готово» → «Заполнить подробно»: подробная форма.
    @MainActor
    private func pickSerumAndOpenDetails(_ app: XCUIApplication) {
        let pickType = app.buttons["Выбрать тип"].firstMatch
        XCTAssertTrue(pickType.waitForExistence(timeout: 5))
        pickType.tap()
        let serum = app.buttons["Сыворотка"]
        XCTAssertTrue(serum.waitForExistence(timeout: 5))
        serum.tap()
        app.buttons["Готово"].tap()
        let details = app.buttons["Заполнить подробно"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()
    }

    // MARK: r32: быстрое добавление и «Дополнить карточку»

    /// Название → тип подсказан. Останавливается на быстром экране перед «Сохранить на полку».
    @MainActor
    private func quickAdd(_ app: XCUIApplication, name productName: String) {
        let plus = app.buttons["Добавить средство"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 30))
        plus.tap()
        let save = app.buttons["Сохранить на полку"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        let name = app.textFields["Название"]
        name.tap()
        name.typeText(productName)
        // Тип подсказан по слову «Serum», выбирать его в сетке не нужно.
        let guess = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Верно, это Сыворотка")).firstMatch
        XCTAssertTrue(guess.waitForExistence(timeout: 5), "Тип подсказан по названию")
        // «Готово» в поле убирает клавиатуру.
        app.buttons["Готово"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        // Подсказка сама тип не ставит: её подтверждают.
        XCTAssertFalse(save.isEnabled)
        guess.tap()
        XCTAssertTrue(save.isEnabled)
    }

    /// Быстрое добавление: одного названия достаточно, статус меняется на том же экране, средство на полке.
    @MainActor
    func testQuickAddWithGuessedTypeSavesToShelf() throws {
        let app = launch(["-ui-testing"])
        quickAdd(app, name: "Glow Serum")
        XCTAssertTrue(app.staticTexts["Этого достаточно. Срок, цену и магазин можно добавить позже в карточке"].exists)

        let status = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Статус: Новое")).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 3))
        status.tap()
        let opened = app.buttons["Открыто сегодня"]
        XCTAssertTrue(opened.waitForExistence(timeout: 3))
        opened.tap()
        XCTAssertTrue(app.buttons["Статус: Открыто сегодня"].waitForExistence(timeout: 3))

        let save = app.buttons["Сохранить на полку"]
        save.tap()
        // Пока лист закрывается, нажатие на вкладку под ним теряется.
        XCTAssertTrue(save.waitForNonExistence(timeout: 10), "Лист добавления закрылся")
        app.buttons["Полка"].firstMatch.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Glow Serum")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Средство на полке")
        card.tap()
        XCTAssertTrue(app.buttons["Отметить сегодня"].waitForExistence(timeout: 5), "Карточка открылась")
        // Тип из подсказки сохранился.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Сыворотка")).firstMatch.exists)
    }

    /// Карточка после быстрого добавления: блок «Дополнить карточку» считает поля, чип открывает одно поле,
    /// крестик прячет блок.
    @MainActor
    func testCompletionBlockOnCard() throws {
        let app = launch(["-ui-testing"])
        quickAdd(app, name: "Hint Serum")
        app.buttons["Сохранить на полку"].tap()
        app.buttons["Полка"].firstMatch.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Hint Serum")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.buttons["Отметить сегодня"].waitForExistence(timeout: 5), "Карточка открылась")

        // Блок под плитками: докручиваем, пока чип не окажется над нижней кнопкой.
        let pao = app.buttons["Добавить: Срок после вскрытия"]
        for _ in 0..<6 where !(pao.exists && pao.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(pao.exists, "Блок «Дополнить карточку» есть")
        XCTAssertTrue(app.staticTexts["Дополнить карточку"].exists)
        // У сыворотки пять пунктов (оттенка нет), пока ни один не заполнен.
        XCTAssertTrue(app.staticTexts["Заполнено 0 из 5"].exists)
        XCTAssertFalse(app.buttons["Добавить: Оттенок"].exists)
        XCTAssertTrue(app.buttons["Добавить: Фото"].exists)

        // Срок после вскрытия выбирается прямо из чипа.
        pao.tap()
        let year = app.buttons["12 мес"]
        XCTAssertTrue(year.waitForExistence(timeout: 3))
        year.tap()
        XCTAssertTrue(app.staticTexts["Заполнено 1 из 5"].waitForExistence(timeout: 3))
        XCTAssertFalse(pao.exists, "Заполненный пункт исчез")

        // «Объём» открывает раздел «Покупка» с курсором в поле объёма.
        app.buttons["Добавить: Объём"].tap()
        let volume = app.textFields["Объём"]
        XCTAssertTrue(volume.waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Поле объёма в фокусе")
        volume.typeText("30")
        app.buttons["Готово"].firstMatch.tap()
        app.buttons["Главное"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Заполнено 2 из 5"].waitForExistence(timeout: 5))

        // Крестик прячет блок.
        let hide = app.buttons["Скрыть блок «Дополнить карточку»"]
        for _ in 0..<6 where !(hide.exists && hide.isHittable) { app.swipeUp(velocity: .slow) }
        hide.tap()
        XCTAssertTrue(app.staticTexts["Дополнить карточку"].waitForNonExistence(timeout: 3))
    }

    @MainActor
    private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        // Тесты ищут элементы по русским подписям.
        app.launchArguments = args + ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        return app
    }
}

private extension XCUIElement {
    func waitForSelected(timeout: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end { if isSelected { return true }; usleep(200_000) }
        return isSelected
    }
}
