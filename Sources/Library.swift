import Foundation
import SQLite3

struct Bookmark: Codable, Identifiable, Hashable {
    var id = UUID()
    var chapterID: UUID
    var offset: Int
    var label: String
}

struct Chapter: Codable, Identifiable, Hashable {
    var id = UUID()
    var title = "新しい章"
    var text = ""
}
struct WritingNotes: Codable, Hashable {
    var plot = ""
    var ideas = ""
    var memo = ""
}
struct Novel: Codable, Identifiable, Hashable {
    var id = UUID()
    var title = "無題の作品"
    var chapters: [Chapter] = [Chapter(title: "第一章")]
    var modified = Date()
    var bookmarks: [Bookmark]?
    var writingNotes: WritingNotes?

    mutating func moveChapter(_ id: UUID, by distance: Int) {
        guard let index = chapters.firstIndex(where: { $0.id == id }), chapters.indices.contains(index + distance) else { return }
        chapters.swapAt(index, index + distance)
    }
    mutating func deleteChapter(_ id: UUID) {
        chapters.removeAll { $0.id == id }
        bookmarks?.removeAll { $0.chapterID == id }
    }

    var plainText: String { ([title] + chapters.map { $0.title + "\n\n" + $0.text }).joined(separator: "\n\n") }

    func duplicated() -> Novel {
        var copy = self
        copy.id = UUID()
        copy.title += " のコピー"
        copy.modified = Date()
        var ids: [UUID: UUID] = [:]
        copy.chapters = chapters.map { chapter in
            var result = chapter; result.id = UUID(); ids[chapter.id] = result.id; return result
        }
        copy.bookmarks = bookmarks?.compactMap { mark in
            guard let chapterID = ids[mark.chapterID] else { return nil }
            return Bookmark(chapterID: chapterID, offset: mark.offset, label: mark.label)
        }
        return copy
    }
}

/// All callers serialize access. Transactions commit a complete work, including chapter order.
final class LibraryDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    init(url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open(url.path, &db) == SQLITE_OK else { throw failure() }
        do {
            try execute("PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL; CREATE TABLE IF NOT EXISTS works (id TEXT PRIMARY KEY, payload BLOB NOT NULL);")
        } catch { sqlite3_close(db); db = nil; throw error }
    }
    deinit { sqlite3_close(db) }
    private func failure() -> NSError {
        NSError(domain: "Shiori.Storage", code: Int(sqlite3_errcode(db)), userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
    }
    private func execute(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw failure() }
    }
    func load() throws -> [Novel] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT payload FROM works", -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        var works: [Novel] = []
        while true {
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE { break }
            guard result == SQLITE_ROW, let bytes = sqlite3_column_blob(statement, 0) else { throw failure() }
            let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
            works.append(try JSONDecoder().decode(Novel.self, from: data))
        }
        return works.sorted { $0.modified > $1.modified }
    }
    func save(_ novel: Novel) throws {
        let data = try JSONEncoder().encode(novel)
        try execute("BEGIN IMMEDIATE")
        do {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO works(id,payload) VALUES (?,?)", -1, &statement, nil) == SQLITE_OK else { throw failure() }
            defer { sqlite3_finalize(statement) }
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            guard sqlite3_bind_text(statement, 1, novel.id.uuidString, -1, transient) == SQLITE_OK else { throw failure() }
            let result = data.withUnsafeBytes { sqlite3_bind_blob(statement, 2, $0.baseAddress, Int32(data.count), transient) }
            guard result == SQLITE_OK, sqlite3_step(statement) == SQLITE_DONE else { throw failure() }
            try execute("COMMIT")
        } catch { try? execute("ROLLBACK"); throw error }
    }
}
