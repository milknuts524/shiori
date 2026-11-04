import XCTest

final class SmallWriterUITests: XCTestCase {
    @MainActor func testEnglishInterfaceAndLanguagePreservation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        if !app.buttons["New Work"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["New Work"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Untitled Work")
        XCTAssertEqual(app.textFields["chapterTitle"].value as? String, "Chapter 1")
        title.tap(); title.typeText("Language Preservation Check\n")
        let editor = app.textViews["chapterEditor"]
        editor.tap(); editor.typeText("A story stays unchanged.")
        XCTAssertTrue(app.buttons["Done"].exists)
        app.buttons["inputShortcut-0"].press(forDuration: 1)
        app.buttons["Edit Shortcut"].tap()
        XCTAssertTrue(app.alerts["Edit Shortcut"].waitForExistence(timeout: 5))
        app.alerts.buttons["Cancel"].tap()
        app.buttons["Done"].tap()
        XCTAssertEqual(app.buttons["tab-プロット"].label, "Plot")
        XCTAssertEqual(app.buttons["tab-アイデア"].label, "Ideas")
        XCTAssertEqual(app.buttons["tab-メモ"].label, "Notes")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Saved · On This Device"].waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Small Writer English editor"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.buttons["infoButton"].tap()
        XCTAssertTrue(app.staticTexts["Small Writer — User Guide"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        XCTAssertEqual(title.value as? String, "Language Preservation Check")
        XCTAssertEqual(editor.value as? String, "A story stays unchanged.")
        XCTAssertEqual(app.buttons["tab-プロット"].label, "プロット")
    }

    @MainActor func testCustomInputShortcutRegistration() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("Custom Shortcut Check\n")
        let editor = app.textViews["chapterEditor"]
        editor.tap(); editor.typeText("ab")
        app.buttons["カーソルを左へ"].tap()
        let shortcut = app.buttons["inputShortcut-0"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
        shortcut.press(forDuration: 1)
        app.buttons["登録文字を変更"].tap()
        let field = app.alerts.textFields["shortcutValue"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let previous = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count))
        XCTAssertFalse(app.alerts.buttons["保存"].isEnabled)
        field.typeText("XYZ")
        app.alerts.buttons["保存"].tap()
        XCTAssertEqual(editor.value as? String, "ab", "Long press must not insert text")
        XCTAssertEqual(shortcut.label, "XYZ")
        shortcut.tap()
        editor.typeText("Q")
        XCTAssertEqual(editor.value as? String, "aXYZQb", "Registration must preserve the insertion point")
        shortcut.press(forDuration: 1)
        app.buttons["登録文字を変更"].tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap(); field.typeText("CANCEL")
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertEqual(shortcut.label, "XYZ")
        XCTAssertEqual(editor.value as? String, "aXYZQb")
        app.buttons["完了"].tap()
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["保存済み · この端末"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.tap()
        XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
        XCTAssertEqual(shortcut.label, "XYZ")
        let configured = XCTAttachment(screenshot: app.screenshot())
        configured.name = "Registered input shortcut after relaunch"
        configured.lifetime = .keepAlways
        add(configured)
        app.buttons["完了"].tap()
        app.buttons["tab-メモ"].tap()
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); shortcut.tap()
        XCTAssertEqual(notes.value as? String, "XYZ", "Registration must be shared by notes and body")
        shortcut.press(forDuration: 1)
        app.buttons["初期値に戻す"].tap()
        XCTAssertEqual(shortcut.label, "「")
        XCTAssertEqual(notes.value as? String, "XYZ", "Reset must not insert text")
        app.buttons["inputShortcut-1"].tap()
        app.buttons["inputShortcut-2"].tap()
        XCTAssertEqual(notes.value as? String, "XYZ」…")
        app.buttons["完了"].tap()
        app.buttons["tab-執筆"].tap()
        editor.tap()
        XCTAssertEqual(shortcut.label, "「")
        app.buttons["完了"].tap()
    }

    @MainActor func testInputToolbarTabsAndCrossWorkSearch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let suffix = String(UUID().uuidString.prefix(6))
        title.tap(); title.typeText("Input Check " + suffix + "\n")
        let body = app.textViews["chapterEditor"]
        body.tap(); body.typeText("ab")
        app.buttons["カーソルを左へ"].tap()
        app.buttons["「"].tap()
        app.buttons["」"].tap()
        app.buttons["…"].tap()
        app.buttons["カーソルを右へ"].tap()
        body.typeText("Z")
        XCTAssertEqual(body.value as? String, "a「」…bZ")
        let toolbar = XCTAttachment(screenshot: app.screenshot())
        toolbar.name = "Input helper toolbar"
        toolbar.lifetime = .keepAlways
        add(toolbar)
        let query = "Needle" + suffix
        body.typeText(" " + query + " body.")
        app.buttons["完了"].tap()
        app.buttons["tab-メモ"].tap()
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); notes.typeText("Memo " + query + ".")
        app.buttons["完了"].tap()
        app.buttons["tab-執筆"].tap()
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["保存済み · この端末"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["新しい作品"].tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("Other Work " + suffix + "\n")
        body.tap(); body.typeText(query + " in another work.")
        app.buttons["完了"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["作品横断検索"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText(query)
        let result = app.buttons.matching(identifier: "searchResult").matching(NSPredicate(format: "label CONTAINS %@", "メモ")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        let searchImage = XCTAttachment(screenshot: app.screenshot())
        searchImage.name = "Cross work search"
        searchImage.lifetime = .keepAlways
        add(searchImage)
        result.tap()
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["novelTitle"].value as? String, "Input Check " + suffix)
        XCTAssertEqual(notes.value as? String, "Memo " + query + ".")
        notes.tap()
        // Tapping moves the insertion point; run the search again to test selected result replacement.
        app.buttons["完了"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["作品横断検索"].tap()
        search.tap(); search.typeText(query)
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        result.tap()
        // A keyboard focus tap would collapse the selection, so only inspect the jump here.
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        app.buttons["tab-執筆"].tap()
        XCTAssertEqual(body.value as? String, "a「」…bZ " + query + " body.")
        let tabs = XCTAttachment(screenshot: app.screenshot())
        tabs.name = "Four writing tabs"
        tabs.lifetime = .keepAlways
        add(tabs)
    }

    @MainActor func testLayoutChaptersNotesAndFont() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["tab-執筆"].exists)
        XCTAssertLessThan(app.buttons["tab-執筆"].frame.midX, app.frame.width / 2)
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
        app.buttons["tab-プロット"].tap()
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); notes.typeText("Plot saved.")
        app.buttons["tab-アイデア"].tap()
        notes.tap(); notes.typeText("Idea saved.")
        app.buttons["tab-メモ"].tap()
        notes.tap(); notes.typeText("Memo saved.")
        app.buttons["完了"].tap()
        app.buttons["tab-執筆"].tap()
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["保存済み · この端末"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        XCTAssertTrue(app.textViews["chapterEditor"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["novelTitle"].value as? String, name)
        XCTAssertEqual(app.textFields["chapterTitle"].value as? String, "First")
        XCTAssertEqual(app.textViews["chapterEditor"].value as? String, "Keep this text.")
        app.buttons["tab-プロット"].tap()
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        XCTAssertEqual(notes.value as? String, "Plot saved.")
        app.buttons["tab-アイデア"].tap()
        XCTAssertEqual(notes.value as? String, "Idea saved.")
        app.buttons["tab-メモ"].tap()
        XCTAssertEqual(notes.value as? String, "Memo saved.")
        let material = XCTAttachment(screenshot: app.screenshot())
        material.name = "Notes after relaunch"
        material.lifetime = .keepAlways
        add(material)
        app.buttons["tab-執筆"].tap()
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
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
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
