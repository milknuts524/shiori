import Foundation
import SQLite3

@main struct StorageChecks {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("library.sqlite")
        var novel = Novel(title: "保存テスト", chapters: [Chapter(title: "一章", text: "日本語\n🌸が"), Chapter(title: "二章", text: "続き")])
        let legacy = try JSONEncoder().encode(novel)
        let legacyDecoded = try JSONDecoder().decode(Novel.self, from: legacy)
        precondition(legacyDecoded.bookmarks == nil)
        precondition(legacyDecoded.writingNotes == nil)
        novel.writingNotes = WritingNotes(plot: "物語の筋", ideas: "着想🌸", memo: "メモ")
        novel.bookmarks = [Bookmark(chapterID: novel.chapters[0].id, offset: 3, label: "目印")]
        let copy = novel.duplicated()
        precondition(copy.writingNotes == novel.writingNotes)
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
        precondition(copy.id != novel.id)
        precondition(copy.chapters[0].id != novel.chapters[0].id)
        precondition(copy.chapters[0].text == novel.chapters[0].text)
        precondition(copy.bookmarks?.first?.chapterID == copy.chapters[0].id)
        precondition(copy.bookmarks?.first?.id != novel.bookmarks?.first?.id)
        precondition(novel.plainText == "保存テスト\n\n一章\n\n日本語\n🌸が\n\n二章\n\n続き")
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
        sqlite3_exec(lock, "ROLLBACK", nil, nil, nil)
        let afterFailure = try blocked.load()
        precondition(afterFailure.first(where: { $0.id == novel.id }) == novel)
        // Invalid data must fail to load rather than silently become an empty library.
        sqlite3_exec(lock, "UPDATE works SET payload = X'00'", nil, nil, nil)
        do { _ = try blocked.load(); fatalError("Expected decoding failure") } catch {}
        print("PASS: Unicode, chapter order, replacement, reopen, 101 works, failed transaction, corrupt payload, legacy migration, bookmark persistence, independent duplication, TXT output, notes persistence, chapter reorder, deletion and bookmark cleanup, cross-field literal search, UTF-16 offsets and result cap")
    }
}
