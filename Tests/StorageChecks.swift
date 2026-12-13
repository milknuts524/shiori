import Foundation
import SQLite3

@main struct StorageChecks {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("library.sqlite")
        var novel = Novel(title: "保存テスト", chapters: [Chapter(title: "一章", text: "日本語\n🌸が"), Chapter(title: "二章", text: "続き")])
        let replacementNovel = Novel(title: "CAT", chapters: [Chapter(title: "CAT", text: "🌸cat CAT cat"), Chapter(title: "second", text: "cat")], writingNotes: WritingNotes(plot: "cat", ideas: "", memo: ""))
        let targetChapter = replacementNovel.chapters[0].id
        let oneChapter = LibraryReplacement.plan(in: [replacementNovel], query: "cat", replacement: "犬🐕", scope: .chapter, workID: replacementNovel.id, chapterID: targetChapter, includeNotes: true)
        precondition(oneChapter.count == 3 && oneChapter.after[0].chapters[0].text == "🌸犬🐕 犬🐕 犬🐕")
        precondition(oneChapter.after[0].chapters[1].text == "cat" && oneChapter.after[0].writingNotes?.plot == "cat")
        precondition(oneChapter.after[0].title == "CAT" && oneChapter.after[0].chapters[0].title == "CAT")
        let all = LibraryReplacement.plan(in: [replacementNovel, replacementNovel.duplicated()], query: "cat", replacement: "", scope: .library, workID: nil, chapterID: nil, includeNotes: true)
        precondition(all.count == 10 && all.after.count == 2 && all.after[0].chapters[0].text == "🌸  ")
        let match = LibrarySearch.find(in: [replacementNovel], query: "cat").first { $0.field == "執筆" }!
        let single = LibraryReplacement.plan(in: [replacementNovel], query: "cat", replacement: "X", scope: .work, workID: replacementNovel.id, chapterID: nil, includeNotes: false, only: match)
        precondition(single.count == 1 && single.after[0].chapters[0].text == "🌸X CAT cat")
        precondition(LibraryReplacement.plan(in: [replacementNovel], query: "", replacement: "x", scope: .library, workID: nil, chapterID: nil, includeNotes: true).count == 0)
        let replacementDB = try LibraryDatabase(url: root.appendingPathComponent("replacement.sqlite"))
        try replacementDB.save(oneChapter.after)
        let replacedReload = try replacementDB.load(); precondition(replacedReload == oneChapter.after)
        try replacementDB.save(oneChapter.before)
        let undoneReload = try replacementDB.load(); precondition(undoneReload == oneChapter.before)
        let legacy = try JSONEncoder().encode(novel)
        let legacyDecoded = try JSONDecoder().decode(Novel.self, from: legacy)
        precondition(legacyDecoded.bookmarks == nil)
        precondition(legacyDecoded.writingNotes == nil)
        novel.writingNotes = WritingNotes(plot: "物語の筋", ideas: "着想🌸", memo: "メモ")
        novel.bookmarks = [Bookmark(chapterID: novel.chapters[0].id, offset: 3, label: "目印")]
        let copy = novel.duplicated()
        precondition(copy.writingNotes == novel.writingNotes)
        let originalFollowing = Chapter(title: "既存の章", text: "この本文を保持")
        for (title, expected) in [
            ("プロローグ", "プロローグ2"), ("プロローグ2", "プロローグ3"),
            ("Scene 9", "Scene 10"), ("第1章", "第2章"), ("", "2")
        ] {
            let original = Chapter(title: title, text: "元の本文")
            var work = Novel(chapters: [original, originalFollowing])
            precondition(work.addChapter(after: UUID()) == nil)
            let id = work.addChapter(after: original.id)
            precondition(work.chapters.count == 3 && work.chapters[1].id == id)
            precondition(work.chapters[1].title == expected && work.chapters[1].text.isEmpty)
            precondition(work.chapters[0] == original && work.chapters[2] == originalFollowing)
        }
        var chapterTest = novel
        let first = chapterTest.chapters[0].id
        let second = chapterTest.chapters[1].id
        chapterTest.moveChapter(first, by: 1)
        precondition(chapterTest.chapters.map(\.id) == [second, first])
        chapterTest.moveChapter(second, by: -1)
        precondition(chapterTest.chapters.map(\.id) == [second, first])
        chapterTest.deleteChapter(first)
        precondition(chapterTest.chapters.map(\.id) == [second])
        precondition(chapterTest.bookmarks?.isEmpty == true)
        precondition(chapterTest.writingNotes == novel.writingNotes)
        chapterTest.deleteChapter(second)
        precondition(chapterTest.chapters.isEmpty)
        let replacementChapter = chapterTest.addChapter()
        precondition(chapterTest.chapters == [Chapter(id: replacementChapter, title: Chapter.numberedTitle(1))])
        precondition(chapterTest.writingNotes == novel.writingNotes)
        precondition(copy.id != novel.id)
        precondition(copy.chapters[0].id != novel.chapters[0].id)
        precondition(copy.chapters[0].text == novel.chapters[0].text)
        precondition(copy.bookmarks?.first?.chapterID == copy.chapters[0].id)
        precondition(copy.bookmarks?.first?.id != novel.bookmarks?.first?.id)
        precondition(novel.plainText == "保存テスト\n\n一章\n\n日本語\n🌸が\n\n二章\n\n続き")
        precondition(novel.textExport(.manuscript) == novel.plainText)
        precondition(!novel.textExport(.manuscript).contains("物語の筋"))
        precondition(novel.textExport(.notes).contains("物語の筋"))
        precondition(!novel.textExport(.notes).contains("日本語"))
        precondition(novel.textExport(.all).contains("日本語"))
        precondition(novel.textExport(.all).contains("着想🌸"))
        let archive = BackupArchive(novels: [novel, copy])
        let decodedBackup = try BackupArchive.decode(archive.encoded())
        precondition(decodedBackup.novels == [novel, copy])
        let restored = decodedBackup.restoredCopies()
        precondition(restored[0].id != novel.id && restored[0].id != restored[1].id)
        precondition(restored[0].chapters.map(\.text) == novel.chapters.map(\.text))
        precondition(restored[0].chapters.map(\.title) == novel.chapters.map(\.title))
        precondition(restored[0].writingNotes == novel.writingNotes)
        precondition(restored[0].bookmarks?.first?.chapterID == restored[0].chapters[0].id)
        precondition(restored[0].bookmarks?.first?.offset == novel.bookmarks?.first?.offset)
        var future = archive; future.version = 99
        do { _ = try BackupArchive.decode(future.encoded()); fatalError("Expected unknown version rejection") } catch BackupError.unsupportedVersion {}
        do { _ = try BackupArchive.decode(Data("corrupt".utf8)); fatalError("Expected corrupt backup rejection") } catch BackupError.invalid {}
        do { _ = try BackupArchive.decode(BackupArchive(novels: [novel, novel]).encoded()); fatalError("Expected duplicate ID rejection") } catch BackupError.invalid {}
        var invalid = novel
        invalid.bookmarks?[0].chapterID = UUID()
        do { _ = try BackupArchive.decode(BackupArchive(novels: [invalid]).encoded()); fatalError("Expected dangling bookmark rejection") } catch BackupError.invalid {}
        let backupDatabaseURL = root.appendingPathComponent("restore.sqlite")
        let backupDatabase = try LibraryDatabase(url: backupDatabaseURL)
        try backupDatabase.save(novel)
        try backupDatabase.save(restored)
        let loadedBackup = try LibraryDatabase(url: backupDatabaseURL).load()
        precondition(loadedBackup.count == 3)
        precondition(loadedBackup.first(where: { $0.id == novel.id }) == novel)
        precondition(loadedBackup.first(where: { $0.id == restored[0].id }) == restored[0])
        // Fail the second work: no first work from this batch may remain committed.
        var restoreLock: OpaquePointer?
        precondition(sqlite3_open(backupDatabaseURL.path, &restoreLock) == SQLITE_OK)
        let rejected = Novel()
        let trigger = "CREATE TRIGGER reject_restore BEFORE INSERT ON works WHEN NEW.id = '" + rejected.id.uuidString + "' BEGIN SELECT RAISE(ABORT, 'test rollback'); END;"
        precondition(sqlite3_exec(restoreLock, trigger, nil, nil, nil) == SQLITE_OK)
        let firstInBatch = Novel()
        do { try backupDatabase.save([firstInBatch, rejected]); fatalError("Expected atomic restore failure") } catch {}
        let afterBatchFailure = try backupDatabase.load()
        precondition(afterBatchFailure.count == 3)
        sqlite3_close(restoreLock)
        var searchable = Novel(title: "Moon", chapters: [Chapter(title: "Moon chapter", text: "🌸Moon moon日本語")])
        searchable.writingNotes = WritingNotes(plot: "Moon plot", ideas: "Moon idea", memo: "Moon memo")
        let results = LibrarySearch.find(in: [searchable], query: "moon")
        precondition(results.count == 7)
        precondition(Set(results.map(\.id)).count == results.count)
        let bodyResults = results.filter { $0.field == "執筆" }
        precondition(bodyResults.map(\.offset) == [2, 7])
        precondition(bodyResults.allSatisfy { ($0.length == 4) })
        precondition(LibrarySearch.find(in: [searchable], query: "日本語").count == 1)
        precondition(LibrarySearch.find(in: [searchable], query: "").isEmpty)
        precondition(LibrarySearch.find(in: [searchable], query: ".*").isEmpty)
        precondition(LibrarySearch.find(in: [searchable, searchable], query: "Moon", limit: 2).count == 2)
        do {
            let db = try LibraryDatabase(url: url)
            try db.save(novel)
            novel.chapters[0].text += "\n再編集"
            try db.save(novel)
            for n in 0..<100 { var other = Novel(); other.title = "作品\(n)"; try db.save(other) }
        }
        do {
            let reopened = try LibraryDatabase(url: url)
            let works = try reopened.load()
            precondition(works.count == 101)
            precondition(works.first(where: { $0.id == novel.id }) == novel)
        }
        // A competing write lock must fail without replacing committed content.
        var lock: OpaquePointer?
        precondition(sqlite3_open(url.path, &lock) == SQLITE_OK)
        defer { sqlite3_close(lock) }
        precondition(sqlite3_exec(lock, "BEGIN IMMEDIATE", nil, nil, nil) == SQLITE_OK)
        let blocked = try LibraryDatabase(url: url)
        var edited = novel; edited.chapters[0].text = "未確定"
        do { try blocked.save(edited); fatalError("Expected lock failure") } catch {}
        do { try blocked.delete(novel.id); fatalError("Expected deletion lock failure") } catch {}
        sqlite3_exec(lock, "ROLLBACK", nil, nil, nil)
        let afterFailure = try blocked.load()
        precondition(afterFailure.first(where: { $0.id == novel.id }) == novel)
        try blocked.delete(novel.id)
        let afterDeletion = try LibraryDatabase(url: url).load()
        precondition(afterDeletion.count == 100)
        precondition(!afterDeletion.contains(where: { $0.id == novel.id }))
        try blocked.delete(novel.id) // Repeated deletion is harmless.
        // Invalid data must fail to load rather than silently become an empty library.
        sqlite3_exec(lock, "UPDATE works SET payload = X'00'", nil, nil, nil)
        do { _ = try blocked.load(); fatalError("Expected decoding failure") } catch {}
        print("PASS: export scopes, backup round trip, restored IDs and bookmarks, corrupt/unsupported backup rejection, atomic restore rollback, Unicode, chapter order, replacement, reopen, 101 works, failed transaction, corrupt payload, legacy migration, bookmark persistence, independent duplication, TXT output, notes persistence, chapter reorder, deletion and bookmark cleanup, cross-field literal search, UTF-16 offsets and result cap")
    }
}
