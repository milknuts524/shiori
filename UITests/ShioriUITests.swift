import XCTest

final class ShioriUITests: XCTestCase {
    @MainActor func testLayoutChaptersNotesAndFont() throws {
        let app = XCUIApplication()
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["writingLabel"].exists)
        XCTAssertLessThan(app.staticTexts["writingLabel"].frame.midX, app.frame.width / 2)
        title.tap()
        XCTAssertTrue((title.value as? String ?? "").isEmpty || title.value as? String == "作品名")
        let name = "Layout Check " + String(UUID().uuidString.prefix(6))
        title.typeText(name + "\n")
        let chapter = app.textFields["chapterTitle"]
        title.tap()
        chapter.tap()
        XCTAssertEqual(title.value as? String, name)
        chapter.typeText("First\n")
        let editor = app.textViews["chapterEditor"]
        editor.tap(); editor.typeText("Keep this text.")
        app.buttons["完了"].tap()
        let compact = XCTAttachment(screenshot: app.screenshot())
        compact.name = "Compact writing screen"
        compact.lifetime = .keepAlways
        add(compact)
        app.buttons["章を追加"].tap()
        chapter.tap(); chapter.typeText("Second\n")
        editor.tap(); editor.typeText("Delete this text.")
        app.buttons["完了"].tap()
        app.buttons["chapterManager"].tap()
        XCTAssertTrue(app.navigationBars["章の管理"].waitForExistence(timeout: 5))
        app.buttons.matching(identifier: "chapterUp").element(boundBy: 1).tap()
        XCTAssertTrue(app.staticTexts["1. Second"].exists)
        app.buttons.matching(identifier: "chapterDelete").element(boundBy: 0).tap()
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertTrue(app.staticTexts["1. Second"].exists)
        app.buttons.matching(identifier: "chapterDelete").element(boundBy: 0).tap()
        app.alerts.buttons["削除"].tap()
        XCTAssertTrue(app.staticTexts["1. First"].exists)
        app.buttons["閉じる"].tap()
        XCTAssertEqual(app.textViews["chapterEditor"].value as? String, "Keep this text.")
        app.buttons["novelMenu"].tap(); app.buttons["文字を大きく"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["文字を小さく"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["プロット・アイデア・メモ"].tap()
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); notes.typeText("Plot saved.")
        app.segmentedControls.buttons["アイデア"].tap()
        notes.tap(); notes.typeText("Idea saved.")
        app.segmentedControls.buttons["メモ"].tap()
        notes.tap(); notes.typeText("Memo saved.")
        app.buttons["閉じる"].firstMatch.tap()
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["保存済み · この端末"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        XCTAssertTrue(app.textViews["chapterEditor"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["novelTitle"].value as? String, name)
        XCTAssertEqual(app.textFields["chapterTitle"].value as? String, "First")
        XCTAssertEqual(app.textViews["chapterEditor"].value as? String, "Keep this text.")
        app.buttons["novelMenu"].tap(); app.buttons["プロット・アイデア・メモ"].tap()
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        XCTAssertEqual(notes.value as? String, "Plot saved.")
        app.segmentedControls.buttons["アイデア"].tap()
        XCTAssertEqual(notes.value as? String, "Idea saved.")
        app.segmentedControls.buttons["メモ"].tap()
        XCTAssertEqual(notes.value as? String, "Memo saved.")
        let material = XCTAttachment(screenshot: app.screenshot())
        material.name = "Notes after relaunch"
        material.lifetime = .keepAlways
        add(material)
        app.buttons["閉じる"].firstMatch.tap()
        app.buttons["infoButton"].firstMatch.tap()
        for _ in 0..<8 { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(app.staticTexts["rightsNotice"].exists)
        XCTAssertEqual(app.staticTexts["rightsNotice"].label, "All rights @milknuts")
        let footer = XCTAttachment(screenshot: app.screenshot())
        footer.name = "Info copyright footer"
        footer.lifetime = .keepAlways
        add(footer)
        app.buttons["閉じる"].tap()
    }

    @MainActor func testWritingBookmarksInfoAndRelaunch() throws {
        let app = XCUIApplication()
        app.launch()
        // Return to the library if an existing work was restored.
        if app.buttons["新しい作品"].exists == false {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists { back.tap() }
        }
        let create = app.buttons["新しい作品"]
        XCTAssertTrue(create.waitForExistence(timeout: 10))
        create.tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        // Clear using keyboard shortcuts to avoid depending on the Japanese edit menu.
        let existing = title.value as? String ?? ""
        title.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        let name = "UI Check " + String(UUID().uuidString.prefix(6))
        title.typeText(name + "\n")
        let editor = app.textViews["chapterEditor"]
        editor.tap()
        editor.typeText("First line.\n" + (1...30).map { "Line \($0) for reading position.\n" }.joined() + "Bookmark here.")
        XCTAssertTrue(app.buttons["完了"].waitForExistence(timeout: 5))
        app.buttons["完了"].tap()
        editor.swipeDown()
        editor.swipeUp()
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["保存済み · この端末"].waitForExistence(timeout: 5))
        app.buttons["novelMenu"].tap()
        app.buttons["ここにしおりを挟む"].tap()
        app.buttons["novelMenu"].tap()
        app.buttons["しおり一覧"].tap()
        XCTAssertTrue(app.navigationBars["しおり"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["しおりはまだありません"].exists)
        app.buttons["閉じる"].tap()
        app.buttons["infoButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Info・使い方"].waitForExistence(timeout: 5))
        let infoScreenshot = XCTAttachment(screenshot: app.screenshot())
        infoScreenshot.name = "Info guide"
        infoScreenshot.lifetime = .keepAlways
        add(infoScreenshot)
        app.buttons["閉じる"].tap()
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["保存済み · この端末"].waitForExistence(timeout: 5))
        if app.buttons["完了"].exists { app.buttons["完了"].tap() }
        let beforeRestart = XCTAttachment(screenshot: app.textViews["chapterEditor"].screenshot())
        beforeRestart.name = "Reading position before restart"
        beforeRestart.lifetime = .keepAlways
        add(beforeRestart)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.textViews["chapterEditor"].waitForExistence(timeout: 10))
        let afterRestart = XCTAttachment(screenshot: app.textViews["chapterEditor"].screenshot())
        afterRestart.name = "Reading position after restart"
        afterRestart.lifetime = .keepAlways
        add(afterRestart)
        XCTAssertEqual(app.textFields["novelTitle"].value as? String, name)
        XCTAssertTrue((app.textViews["chapterEditor"].value as? String ?? "").contains("Bookmark here."))
        app.buttons["novelMenu"].tap()
        app.buttons["しおり一覧"].tap()
        XCTAssertFalse(app.staticTexts["しおりはまだありません"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Bookmarks after relaunch"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.buttons["bookmarkRow"].firstMatch.tap()
        XCTAssertFalse(app.navigationBars["しおり"].exists)
        app.buttons["novelMenu"].tap()
        app.buttons["作品を複製"].tap()
        XCTAssertTrue(app.textFields["novelTitle"].waitForExistence(timeout: 5))
        // Navigation recreates the editor after the copy is selected.
        let copyReady = NSPredicate(format: "value == %@", name + " のコピー")
        expectation(for: copyReady, evaluatedWith: app.textFields["novelTitle"])
        waitForExpectations(timeout: 5)
        XCTAssertTrue((app.textViews["chapterEditor"].value as? String ?? "").contains("Bookmark here."))
        app.buttons["novelMenu"].tap()
        app.buttons["しおり一覧"].tap()
        let copiedBookmark = app.buttons["bookmarkRow"].firstMatch
        XCTAssertTrue(copiedBookmark.waitForExistence(timeout: 5))
        copiedBookmark.press(forDuration: 1)
        app.buttons["しおりを削除"].tap()
        XCTAssertTrue(app.staticTexts["しおりはまだありません"].waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()
        app.buttons["novelMenu"].tap()
        app.buttons["TXT書き出し"].tap()
        let export = app.buttons["移動"].firstMatch
        XCTAssertTrue(export.waitForExistence(timeout: 10))
        let exportScreenshot = XCTAttachment(screenshot: app.screenshot())
        exportScreenshot.name = "TXT export destination"
        exportScreenshot.lifetime = .keepAlways
        add(exportScreenshot)
        export.tap()
        XCTAssertTrue(app.textViews["chapterEditor"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.alerts["書き出しできませんでした"].exists)
    }
}
