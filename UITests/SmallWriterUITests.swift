import XCTest

final class SmallWriterUITests: XCTestCase {
    @MainActor private func selectSection(_ name: String, app: XCUIApplication) {
        if app.textViews["referenceEditor-top"].exists {
            app.buttons["toggleDualReference"].tap()
        }
        if app.buttons["sectionMenu"].exists { app.buttons["sectionMenu"].tap() }
        app.buttons["tab-" + name].tap()
    }

    @MainActor func testAdaptiveEditorSheets() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        let editor = app.textViews["chapterEditor"]
        if !editor.waitForExistence(timeout: 5) { app.buttons["新しい作品"].tap() }
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.buttons["chapterManager"].tap()
        XCTAssertTrue(app.buttons["閉じる"].waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["ここにしおりを挟む"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["しおり一覧"].tap()
        XCTAssertTrue(app.buttons["bookmarkRow"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()
        app.buttons["infoButton"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Small Writer — 使い方"].waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["workCloudSync"].tap()
        XCTAssertTrue(app.switches["enableCloudSync"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["enableCloudSync"].value as? String, "0")
        app.buttons["閉じる"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["作品横断検索"].firstMatch.tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
    }

    /// Opt-in integration test. Use Device Hub Open/Closed when phase markers appear.
    @MainActor func testDuoFoldingKeepsLiveDraft() throws {
        guard ProcessInfo.processInfo.environment["SW_DUO_FOLD_TEST"] == "1" else { throw XCTSkip("Requires Device Hub posture control") }
        let device = XCUIDevice.shared
        device.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists {
            if app.buttons["BackButton"].exists { app.buttons["BackButton"].tap() }
            else { app.navigationBars.buttons.element(boundBy: 0).tap() }
        }
        app.buttons["新しい作品"].tap()
        let editor = app.textViews["chapterEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let draft = "DuoFoldDraft " + UUID().uuidString
        editor.tap(); editor.typeText(draft)
        let closedWidth = app.frame.width
        print("DUO_WAIT_OPEN width=\(closedWidth)")
        let opened = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.width > closedWidth + 100 }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [opened], timeout: 90), .completed)
        XCTAssertEqual(editor.value as? String, draft)
        editor.typeText(" after-open")
        let upper = app.textViews["referenceEditor-top"]
        let lower = app.textViews["referenceEditor-bottom"]
        XCTAssertTrue(upper.waitForExistence(timeout: 5))
        XCTAssertTrue(lower.exists)
        if !app.buttons["referencePicker-top"].label.contains("プロット") {
            app.buttons["referencePicker-top"].tap(); app.buttons["プロット"].tap()
        }
        if !app.buttons["referencePicker-bottom"].label.contains("メモ") {
            app.buttons["referencePicker-bottom"].tap(); app.buttons["メモ"].tap()
        }
        upper.tap(); upper.typeText("DuoPlot reference")
        lower.tap(); lower.typeText("DuoMemo reference")
        app.buttons["referencePicker-top"].tap()
        app.buttons["アイデア"].tap()
        let idea = "DuoIdea reference " + draft
        upper.tap(); upper.typeText(idea)
        XCTAssertEqual(lower.value as? String, "DuoMemo reference")
        app.buttons["referencePicker-top"].tap()
        app.buttons["プロット"].tap()
        XCTAssertEqual(upper.value as? String, "DuoPlot reference")
        if app.buttons["完了"].exists { app.buttons["完了"].tap() }
        app.buttons["novelMenu"].tap(); app.buttons["作品横断検索"].firstMatch.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText(idea)
        let result = app.buttons["searchResult"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5)); result.tap()
        XCTAssertTrue(upper.waitForExistence(timeout: 5))
        XCTAssertEqual(upper.value as? String, idea)
        XCTAssertEqual(lower.value as? String, "DuoMemo reference")
        editor.tap()
        let caretMarker = "CARET_MARKER"
        editor.typeText(caretMarker)
        let beforeFold = editor.value as? String ?? ""
        XCTAssertEqual(beforeFold.replacingOccurrences(of: caretMarker, with: ""), draft + " after-open")
        let expected = beforeFold.replacingOccurrences(of: caretMarker, with: caretMarker + " after-close")
        let openShot = XCTAttachment(screenshot: app.screenshot()); openShot.name = "Duo open keyboard"; openShot.lifetime = .keepAlways; add(openShot)
        print("DUO_WAIT_CLOSED")
        let folded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.width < closedWidth + 20 }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [folded], timeout: 90), .completed)
        XCTAssertEqual(editor.value as? String, beforeFold)
        XCTAssertFalse(app.textViews["referenceEditor-top"].exists)
        XCTAssertFalse(app.textViews["referenceEditor-bottom"].exists)
        editor.typeText(" after-close")
        let closeShot = XCTAttachment(screenshot: app.screenshot()); closeShot.name = "Duo closed keyboard"; closeShot.lifetime = .keepAlways; add(closeShot)
        app.buttons["完了"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, expected)
    }

    /// Run on Duo/iPhone and repeat the Duo fold/unfold cases manually in Device Hub.
    @MainActor func testRotationKeepsDraftAndChapter() throws {
        let device = XCUIDevice.shared
        device.orientation = .portrait
        defer { device.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists {
            if app.buttons["BackButton"].exists { app.buttons["BackButton"].tap() }
            else { app.navigationBars.buttons.element(boundBy: 0).tap() }
        }
        if !app.buttons["新しい作品"].exists, app.buttons["TopOverflowBarButtonItem"].exists {
            app.buttons["TopOverflowBarButtonItem"].tap()
        }
        app.buttons["新しい作品"].tap()
        if app.buttons["サイドバーを非表示"].exists { app.buttons["サイドバーを非表示"].firstMatch.tap() }
        let editor = app.textViews["chapterEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let draft = "ResizeDraft " + UUID().uuidString
        editor.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 2) { editor.tap() }
        editor.typeText(draft)
        device.orientation = .landscapeLeft
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, draft)
        device.orientation = .portrait
        XCTAssertEqual(editor.value as? String, draft)
        app.buttons["完了"].tap()
        selectSection("プロット", app: app)
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); notes.typeText("ResizeNote")
        device.orientation = .landscapeRight
        XCTAssertEqual(notes.value as? String, "ResizeNote")
        device.orientation = .portrait
        app.buttons["完了"].tap()
        selectSection("執筆", app: app)
        XCTAssertEqual(editor.value as? String, draft)
        app.terminate(); app.launch()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, draft)
    }

    @MainActor func testCloudSyncSettingsWithoutUploading() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["cloudSync"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        let cloud = app.buttons["cloudSync"]
        XCTAssertTrue(cloud.waitForExistence(timeout: 5))
        cloud.tap()
        XCTAssertTrue(app.switches["enableCloudSync"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["enableCloudSync"].value as? String, "0")
        XCTAssertFalse(app.buttons["syncNow"].isEnabled)
        XCTAssertTrue(app.staticTexts["iCloud同期はオフ"].exists)
        app.buttons["閉じる"].tap()
    }

    @MainActor func testReplacementAndUndo() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let editor = app.textViews["chapterEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap(); editor.typeText("ReplaceToken CAT ReplaceToken")
        app.buttons["完了"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["作品横断検索"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText("ReplaceToken")
        app.buttons["置換"].tap()
        let replacement = app.textFields["replacementText"]
        XCTAssertTrue(replacement.waitForExistence(timeout: 5))
        replacement.tap(); replacement.typeText("NEW")
        let one = app.buttons["replaceOne"].firstMatch
        XCTAssertTrue(one.waitForExistence(timeout: 5))
        one.tap()
        XCTAssertTrue(app.alerts["置換を確認"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.alerts.staticTexts["1作品・1箇所を置換して保存します。"].exists)
        app.alerts.buttons["置換する"].tap()
        app.buttons["直前の置換を取り消す"].tap()
        app.buttons["replaceAll"].tap()
        XCTAssertTrue(app.alerts["置換を確認"].waitForExistence(timeout: 5))
        app.alerts.buttons["置換する"].tap()
        let undo = app.buttons["直前の置換を取り消す"]
        let enabled = NSPredicate(format: "enabled == true")
        expectation(for: enabled, evaluatedWith: undo)
        waitForExpectations(timeout: 5)
        undo.tap()
        app.buttons["閉じる"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "ReplaceToken CAT ReplaceToken")
        app.terminate(); app.launch()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "ReplaceToken CAT ReplaceToken")
    }

    @MainActor func testWorkSwipeDeletionAndCompactSections() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let name = "Deletion Check " + UUID().uuidString.prefix(8)
        title.tap(); title.typeText(name + "\n")
        XCTAssertTrue(app.buttons["sectionMenu"].exists)
        selectSection("プロット", app: app)
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); notes.typeText("Keep until confirmed")
        app.buttons["完了"].tap()
        selectSection("執筆", app: app)
        app.buttons["保存"].tap()
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Compact editor sections"; shot.lifetime = .keepAlways; add(shot)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let row = app.cells.containing(.staticText, identifier: name).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        app.buttons["削除"].tap()
        XCTAssertTrue(app.alerts["作品を削除しますか？"].waitForExistence(timeout: 5))
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertTrue(row.exists)
        row.swipeLeft()
        app.buttons["削除"].tap()
        app.alerts.buttons["削除"].tap()
        let removed = NSPredicate(format: "exists == false")
        expectation(for: removed, evaluatedWith: row)
        waitForExpectations(timeout: 5)
        app.terminate(); app.launch()
        XCTAssertFalse(app.staticTexts[name].exists)
    }

    @MainActor func testExportScopesAndBackupRestore() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let name = "Backup Check " + UUID().uuidString.prefix(8)
        title.tap(); title.typeText(name + "\n")
        let editor = app.textViews["chapterEditor"]
        editor.tap(); editor.typeText("Manuscript backup text.")
        app.buttons["完了"].tap()
        selectSection("プロット", app: app)
        let notes = app.textViews["notesEditor"]
        notes.tap(); notes.typeText("Plot backup text.")
        app.buttons["完了"].tap()
        selectSection("執筆", app: app)
        app.buttons["novelMenu"].tap(); app.buttons["ここにしおりを挟む"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["TXT書き出し"].tap()
        XCTAssertTrue(app.buttons["export-本文のみ"].exists)
        XCTAssertTrue(app.buttons["export-資料のみ"].exists)
        XCTAssertTrue(app.buttons["export-すべて"].exists)
        app.buttons["export-すべて"].tap()
        XCTAssertTrue(app.buttons["移動"].waitForExistence(timeout: 10))
        app.buttons["移動"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["backupMenu"].tap()
        app.buttons["backupExport"].tap()
        XCTAssertTrue(app.buttons["移動"].waitForExistence(timeout: 10))
        app.buttons["移動"].tap()
        if app.buttons["置き換える"].waitForExistence(timeout: 2) { app.buttons["置き換える"].tap() }
        XCTAssertTrue(app.buttons["backupMenu"].waitForExistence(timeout: 10))
        app.buttons["backupMenu"].tap(); app.buttons["backupImport"].tap()
        let backup = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Small Writer Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 10))
        backup.tap()
        XCTAssertTrue(app.alerts["バックアップ"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["Small Writerの有効なバックアップではありません。"].exists)
        app.alerts.buttons["閉じる"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, name + "（復元）")
        XCTAssertEqual(editor.value as? String, "Manuscript backup text.")
        selectSection("プロット", app: app)
        XCTAssertEqual(notes.value as? String, "Plot backup text.")
        selectSection("執筆", app: app)
        app.buttons["novelMenu"].tap(); app.buttons["しおり一覧"].tap()
        XCTAssertTrue(app.buttons["bookmarkRow"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        XCTAssertEqual(title.value as? String, name + "（復元）")
        XCTAssertEqual(editor.value as? String, "Manuscript backup text.")
    }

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
        app.buttons["sectionMenu"].tap()
        XCTAssertEqual(app.buttons["tab-プロット"].label, "Plot")
        XCTAssertEqual(app.buttons["tab-アイデア"].label, "Ideas")
        XCTAssertEqual(app.buttons["tab-メモ"].label, "Notes")
        app.buttons["tab-執筆"].tap()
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
        app.buttons["sectionMenu"].tap()
        XCTAssertEqual(app.buttons["tab-プロット"].label, "プロット")
        app.buttons["tab-執筆"].tap()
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
        selectSection("メモ", app: app)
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
        selectSection("執筆", app: app)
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
        selectSection("メモ", app: app)
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); notes.typeText("Memo " + query + ".")
        app.buttons["完了"].tap()
        selectSection("執筆", app: app)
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
        selectSection("執筆", app: app)
        XCTAssertEqual(body.value as? String, "a「」…bZ " + query + " body.")
        let tabs = XCTAttachment(screenshot: app.screenshot())
        tabs.name = "Four writing tabs"
        tabs.lifetime = .keepAlways
        add(tabs)
    }

    @MainActor func testLayoutChaptersNotesAndFont() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP", "-cloudSyncEnabled", "NO"]
        app.launch()
        if !app.buttons["新しい作品"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        app.buttons["新しい作品"].tap()
        let title = app.textFields["novelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let sectionControl = app.buttons["sectionMenu"].exists ? app.buttons["sectionMenu"] : app.buttons["tab-執筆"]
        XCTAssertTrue(sectionControl.exists)
        XCTAssertLessThan(sectionControl.frame.midX, app.frame.width / 2)
        title.tap()
        XCTAssertTrue((title.value as? String ?? "").isEmpty || title.value as? String == "作品名")
        let name = "Layout Check " + String(UUID().uuidString.prefix(6))
        title.typeText(name + "\n")
        let chapter = app.textFields["chapterTitle"]
        title.tap()
        chapter.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertEqual(title.value as? String, name)
        let firstTitle = try XCTUnwrap(chapter.value as? String)
        XCTAssertFalse(firstTitle.isEmpty)
        chapter.typeText("First\n")
        let editor = app.textViews["chapterEditor"]
        editor.typeText("Keep this text.")
        app.buttons["完了"].tap()
        let compact = XCTAttachment(screenshot: app.screenshot())
        compact.name = "Compact writing screen"
        compact.lifetime = .keepAlways
        add(compact)
        app.buttons["章を追加"].tap()
        chapter.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let secondTitle = try XCTUnwrap(chapter.value as? String)
        XCTAssertFalse(secondTitle.isEmpty)
        chapter.typeText("Second\n")
        editor.tap(); editor.typeText("Delete this text.")
        app.buttons["完了"].tap()
        app.buttons["chapterManager"].tap()
        XCTAssertTrue(app.navigationBars["章の管理"].waitForExistence(timeout: 5))
        app.buttons.matching(identifier: "chapterUp").element(boundBy: 1).tap()
        XCTAssertTrue(app.staticTexts["1. \(secondTitle)Second"].exists)
        app.buttons.matching(identifier: "chapterDelete").element(boundBy: 0).tap()
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertTrue(app.staticTexts["1. \(secondTitle)Second"].exists)
        app.buttons.matching(identifier: "chapterDelete").element(boundBy: 0).tap()
        app.alerts.buttons["削除"].tap()
        XCTAssertTrue(app.staticTexts["1. \(firstTitle)First"].exists)
        app.buttons["閉じる"].tap()
        XCTAssertEqual(app.textViews["chapterEditor"].value as? String, "Keep this text.")
        app.buttons["chapterManager"].tap()
        app.staticTexts["1. \(firstTitle)First"].press(forDuration: 1)
        app.buttons["次の章を追加"].tap()
        XCTAssertEqual(chapter.value as? String, "\(firstTitle)First2")
        app.buttons["chapterManager"].tap()
        let insertedRow = app.staticTexts["2. \(firstTitle)First2"]
        XCTAssertTrue(insertedRow.waitForExistence(timeout: 5))
        insertedRow.swipeLeft()
        app.buttons["削除"].tap()
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertTrue(insertedRow.exists)
        insertedRow.swipeLeft()
        app.buttons["削除"].tap()
        app.alerts.buttons["削除"].tap()
        XCTAssertFalse(insertedRow.exists)
        app.buttons["閉じる"].tap()
        XCTAssertEqual(editor.value as? String, "Keep this text.")
        app.buttons["novelMenu"].tap(); app.buttons["文字を大きく"].tap()
        app.buttons["novelMenu"].tap(); app.buttons["文字を小さく"].tap()
        selectSection("プロット", app: app)
        let notes = app.textViews["notesEditor"]
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.tap(); notes.typeText("Plot saved.")
        selectSection("アイデア", app: app)
        notes.tap(); notes.typeText("Idea saved.")
        selectSection("メモ", app: app)
        notes.tap(); notes.typeText("Memo saved.")
        app.buttons["完了"].tap()
        selectSection("執筆", app: app)
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["保存済み · この端末"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        XCTAssertTrue(app.textViews["chapterEditor"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["novelTitle"].value as? String, name)
        XCTAssertEqual(app.textFields["chapterTitle"].value as? String, "\(firstTitle)First")
        XCTAssertEqual(app.textViews["chapterEditor"].value as? String, "Keep this text.")
        selectSection("プロット", app: app)
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        XCTAssertEqual(notes.value as? String, "Plot saved.")
        selectSection("アイデア", app: app)
        XCTAssertEqual(notes.value as? String, "Idea saved.")
        selectSection("メモ", app: app)
        XCTAssertEqual(notes.value as? String, "Memo saved.")
        let material = XCTAttachment(screenshot: app.screenshot())
        material.name = "Notes after relaunch"
        material.lifetime = .keepAlways
        add(material)
        selectSection("執筆", app: app)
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
        app.buttons["export-本文のみ"].tap()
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
