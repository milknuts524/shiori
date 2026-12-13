import Foundation
import SQLite3

enum L10n {
    static func text(_ key: String) -> String { NSLocalizedString(key, value: key, comment: "") }
    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: Locale.current, arguments: arguments)
    }
}

enum TextExportScope: String, CaseIterable, Identifiable {
    case manuscript = "本文のみ", notes = "資料のみ", all = "すべて"
    var id: String { rawValue }
}

enum BackupError: LocalizedError {
    case invalid, unsupportedVersion, storageUnavailable
    var errorDescription: String? {
        switch self {
        case .invalid: return L10n.text("Small Writerの有効なバックアップではありません。")
        case .unsupportedVersion: return L10n.text("このバックアップの形式には対応していません。アプリを更新してください。")
        case .storageUnavailable: return L10n.text("保存データを開けないため復元できません。")
        }
    }
}

/// A versioned, portable snapshot. UserDefaults and device-specific reading positions are excluded.
struct BackupArchive: Codable {
    var format = "com.milknuts.smallwriter.backup"
    var version = 1
    var createdAt = Date()
    var novels: [Novel]

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
    static func decode(_ data: Data) throws -> BackupArchive {
        let archive: BackupArchive
        do { archive = try JSONDecoder().decode(BackupArchive.self, from: data) }
        catch { throw BackupError.invalid }
        guard archive.format == "com.milknuts.smallwriter.backup" else { throw BackupError.invalid }
        guard archive.version == 1 else { throw BackupError.unsupportedVersion }
        guard Set(archive.novels.map(\.id)).count == archive.novels.count else { throw BackupError.invalid }
        var chapterIDs: Set<UUID> = []
        for novel in archive.novels {
            for chapter in novel.chapters {
                guard chapterIDs.insert(chapter.id).inserted else { throw BackupError.invalid }
            }
            let ids = Set(novel.chapters.map(\.id))
            let marks = novel.bookmarks ?? []
            guard Set(marks.map(\.id)).count == marks.count,
                  marks.allSatisfy({ ids.contains($0.chapterID) && $0.offset >= 0 }) else { throw BackupError.invalid }
        }
        return archive
    }
    static func read(from url: URL) throws -> BackupArchive {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        return try decode(Data(contentsOf: url))
    }
    func restoredCopies() -> [Novel] {
        novels.map { novel in
            var copy = novel.duplicated()
            copy.title = L10n.format("%@（復元）", novel.title)
            return copy
        }
    }
}

struct Bookmark: Codable, Identifiable, Hashable {
    var id = UUID()
    var chapterID: UUID
    var offset: Int
    var label: String
}

struct Chapter: Codable, Identifiable, Hashable {
    var id = UUID()
    var title = L10n.text("新しい章")
    var text = ""

    static func numberedTitle(_ number: Int) -> String {
        L10n.format("第%@章", String(number))
    }
}
struct WritingNotes: Codable, Hashable {
    var plot = ""
    var ideas = ""
    var memo = ""
}
struct Novel: Codable, Identifiable, Hashable {
    var id = UUID()
    var title = L10n.text("無題の作品")
    var chapters: [Chapter] = [Chapter(title: Chapter.numberedTitle(1))]
    var modified = Date()
    var bookmarks: [Bookmark]?
    var writingNotes: WritingNotes?

    mutating func addChapter() -> UUID {
        let titles = Set(chapters.map(\.title))
        var number = chapters.count + 1
        while titles.contains(Chapter.numberedTitle(number)) { number += 1 }
        let chapter = Chapter(title: Chapter.numberedTitle(number))
        chapters.append(chapter)
        return chapter.id
    }

    mutating func addChapter(after id: UUID) -> UUID? {
        guard let index = chapters.firstIndex(where: { $0.id == id }) else { return nil }
        let title = chapters[index].title
        let nextTitle: String
        if let range = title.range(of: "[0-9]+(?=章?$)", options: .regularExpression),
           let number = Int(title[range]), number < Int.max {
            nextTitle = title.replacingCharacters(in: range, with: String(number + 1))
        } else {
            nextTitle = title + "2"
        }
        let chapter = Chapter(title: nextTitle)
        chapters.insert(chapter, at: index + 1)
        return chapter.id
    }

    mutating func moveChapter(_ id: UUID, by distance: Int) {
        guard let index = chapters.firstIndex(where: { $0.id == id }), chapters.indices.contains(index + distance) else { return }
        chapters.swapAt(index, index + distance)
    }
    mutating func deleteChapter(_ id: UUID) {
        chapters.removeAll { $0.id == id }
        bookmarks?.removeAll { $0.chapterID == id }
    }

    var plainText: String { ([title] + chapters.map { $0.title + "\n\n" + $0.text }).joined(separator: "\n\n") }

    func textExport(_ scope: TextExportScope) -> String {
        let notes = writingNotes ?? WritingNotes()
        let sections = [("プロット", notes.plot), ("アイデア", notes.ideas), ("メモ", notes.memo)]
            .map { L10n.text($0.0) + "\n\n" + $0.1 }.joined(separator: "\n\n")
        switch scope {
        case .manuscript: return plainText
        case .notes: return title + "\n\n" + sections
        case .all: return plainText + "\n\n" + sections
        }
    }

    func hasSameContent(as other: Novel) -> Bool {
        var value = self
        value.modified = other.modified
        return value == other
    }
    func duplicated() -> Novel {
        var copy = self
        copy.id = UUID()
        copy.title = L10n.format("%@ のコピー", title)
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
            try execute("CREATE TABLE IF NOT EXISTS sync_work (id TEXT PRIMARY KEY, revision TEXT NOT NULL, dirty INTEGER NOT NULL, base BLOB, serverRevision TEXT); CREATE TABLE IF NOT EXISTS sync_meta (key TEXT PRIMARY KEY, value BLOB NOT NULL);")
            var migration: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT 1 FROM works WHERE id NOT IN (SELECT id FROM sync_work) LIMIT 1", -1, &migration, nil) == SQLITE_OK else { throw failure() }
            let migrationResult = sqlite3_step(migration)
            sqlite3_finalize(migration)
            guard migrationResult == SQLITE_ROW || migrationResult == SQLITE_DONE else { throw failure() }
            if migrationResult == SQLITE_ROW { try execute("INSERT OR IGNORE INTO sync_work(id, revision, dirty) SELECT id, lower(hex(randomblob(16))), 1 FROM works;") }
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
    func delete(_ id: UUID) throws {
        try execute("BEGIN IMMEDIATE")
        do { try removeWork(id); try markForSync(id); try execute("COMMIT") }
        catch { try? execute("ROLLBACK"); throw error }
    }
    private func removeWork(_ id: UUID) throws {
        try syncSQL("DELETE FROM works WHERE id = ?", strings: [id.uuidString])
    }

    func save(_ novel: Novel) throws { try save([novel]) }

    /// Restoring a library commits every work together, or leaves the database unchanged.
    func save(_ novels: [Novel]) throws {
        try execute("BEGIN IMMEDIATE")
        do {
            for novel in novels { try write(novel) }
            try execute("COMMIT")
        } catch { try? execute("ROLLBACK"); throw error }
    }
    private func write(_ novel: Novel, enqueueSync: Bool = true) throws {
        let data = try JSONEncoder().encode(novel)
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO works(id,payload) VALUES (?,?)", -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_bind_text(statement, 1, novel.id.uuidString, -1, transient) == SQLITE_OK else { throw failure() }
        let result = data.withUnsafeBytes { sqlite3_bind_blob(statement, 2, $0.baseAddress, Int32(data.count), transient) }
        guard result == SQLITE_OK, sqlite3_step(statement) == SQLITE_DONE else { throw failure() }
        if enqueueSync { try markForSync(novel.id) }
    }

}

struct SearchHit: Identifiable, Hashable, Sendable {
    var navigationID = UUID()
    var novelID: UUID
    var chapterID: UUID?
    var field: String
    var offset: Int
    var length: Int
    var workTitle: String
    var location: String
    var excerpt: String
    var id: String { "\(novelID)-\(chapterID?.uuidString ?? "work")-\(field)-\(offset)" }
}

enum LibrarySearch {
    /// Literal, case-insensitive search; bounded results keep very short queries inexpensive.
    static func find(in novels: [Novel], query: String, limit: Int = 200) -> [SearchHit] {
        guard !query.isEmpty, limit > 0 else { return [] }
        var hits: [SearchHit] = []
        for novel in novels {
            var fields: [(String, UUID?, String, String)] = [("作品名", nil, L10n.text("作品名"), novel.title)]
            for chapter in novel.chapters {
                fields.append(("章名", chapter.id, L10n.format("%@・章名", chapter.title), chapter.title))
                fields.append(("執筆", chapter.id, chapter.title, chapter.text))
            }
            fields += [("プロット", nil, L10n.text("プロット"), novel.writingNotes?.plot ?? ""),
                       ("アイデア", nil, L10n.text("アイデア"), novel.writingNotes?.ideas ?? ""),
                       ("メモ", nil, L10n.text("メモ"), novel.writingNotes?.memo ?? "")]
            for (field, chapter, label, string) in fields {
                let text = string as NSString
                var start = 0
                while start < text.length {
                    let range = text.range(of: query, options: [.caseInsensitive], range: NSRange(location: start, length: text.length - start))
                    guard range.location != NSNotFound else { break }
                    let excerptStart = max(0, range.location - 24)
                    let excerptRange = text.rangeOfComposedCharacterSequences(for: NSRange(location: excerptStart, length: min(text.length - excerptStart, range.length + 60)))
                    hits.append(SearchHit(novelID: novel.id, chapterID: chapter, field: field, offset: range.location, length: range.length, workTitle: novel.title, location: label, excerpt: text.substring(with: excerptRange).replacingOccurrences(of: "\n", with: " ")))
                    if hits.count >= limit { return hits }
                    start = range.location + max(1, range.length)
                }
            }
        }
        return hits
    }
}


enum ReplacementScope: String, CaseIterable, Identifiable {
    case chapter = "現在の章", work = "現在の作品", library = "全作品"
    var id: String { rawValue }
}

struct ReplacementPlan {
    var before: [Novel]
    var after: [Novel]
    var count: Int
}

enum LibraryReplacement {
    /// Match the search engine's literal, case-insensitive UTF-16 ranges, then edit backwards.
    static func plan(in novels: [Novel], query: String, replacement: String,
                     scope: ReplacementScope, workID: UUID?, chapterID: UUID?,
                     includeNotes: Bool, only hit: SearchHit? = nil) -> ReplacementPlan {
        guard !query.isEmpty else { return ReplacementPlan(before: [], after: [], count: 0) }
        var before: [Novel] = [], after: [Novel] = [], count = 0
        for original in novels where scope == .library || original.id == workID {
            var copy = original
            func replacing(_ value: String, field: String, chapter: UUID?) -> String {
                if let hit, hit.novelID != original.id || hit.field != field || hit.chapterID != chapter { return value }
                let source = value as NSString
                var ranges: [NSRange] = [], start = 0
                while start < source.length {
                    let range = source.range(of: query, options: .caseInsensitive, range: NSRange(location: start, length: source.length - start))
                    guard range.location != NSNotFound, range.length > 0 else { break }
                    if hit == nil || (hit!.offset == range.location && hit!.length == range.length) { ranges.append(range) }
                    start = NSMaxRange(range)
                }
                let result = NSMutableString(string: value)
                for range in ranges.reversed() { result.replaceCharacters(in: range, with: replacement) }
                if result as String != value { count += ranges.count }
                return result as String
            }
            for index in copy.chapters.indices where scope != .chapter || copy.chapters[index].id == chapterID {
                copy.chapters[index].text = replacing(copy.chapters[index].text, field: "執筆", chapter: copy.chapters[index].id)
            }
            if includeNotes && scope != .chapter, var notes = copy.writingNotes {
                notes.plot = replacing(notes.plot, field: "プロット", chapter: nil)
                notes.ideas = replacing(notes.ideas, field: "アイデア", chapter: nil)
                notes.memo = replacing(notes.memo, field: "メモ", chapter: nil)
                copy.writingNotes = notes
            }
            if copy != original { copy.modified = Date(); before.append(original); after.append(copy) }
        }
        return ReplacementPlan(before: before, after: after, count: count)
    }
}


struct SyncWork {
    var id: UUID
    var revision: String
    var novel: Novel? // nil is a durable deletion marker, never a hard cloud deletion.
    var base: Data?
    var serverRevision: String?
    var dirty: Bool
}

extension LibraryDatabase {
    private func syncSQL(_ sql: String, strings: [String] = [], blobs: [Data?] = []) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        var index: Int32 = 1
        for value in strings {
            guard sqlite3_bind_text(statement, index, value, -1, transient) == SQLITE_OK else { throw failure() }
            index += 1
        }
        for value in blobs {
            let result: Int32
            if let value { result = value.withUnsafeBytes { sqlite3_bind_blob(statement, index, $0.baseAddress, Int32(value.count), transient) } }
            else { result = sqlite3_bind_null(statement, index) }
            guard result == SQLITE_OK else { throw failure() }
            index += 1
        }
        guard sqlite3_step(statement) == SQLITE_DONE else { throw failure() }
    }
    private func markForSync(_ id: UUID) throws {
        try syncSQL("INSERT INTO sync_work(id,revision,dirty) VALUES(?,?,1) ON CONFLICT(id) DO UPDATE SET revision=excluded.revision,dirty=1", strings: [id.uuidString, UUID().uuidString])
    }
    func syncMetadata(_ key: String) throws -> Data? {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT value FROM sync_meta WHERE key=?", -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_bind_text(statement, 1, key, -1, transient) == SQLITE_OK else { throw failure() }
        let result = sqlite3_step(statement)
        if result == SQLITE_DONE { return nil }
        guard result == SQLITE_ROW, let bytes = sqlite3_column_blob(statement, 0) else { throw failure() }
        return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
    }
    func setSyncMetadata(_ key: String, _ value: Data?) throws {
        if let value { try syncSQL("INSERT OR REPLACE INTO sync_meta(key,value) VALUES(?,?)", strings: [key], blobs: [value]) }
        else { try syncSQL("DELETE FROM sync_meta WHERE key=?", strings: [key]) }
    }
    func syncWorks(pendingOnly: Bool = false) throws -> [SyncWork] {
        var statement: OpaquePointer?
        let sql = "SELECT s.id,s.revision,s.dirty,s.base,s.serverRevision,w.payload FROM sync_work s LEFT JOIN works w ON w.id=s.id" + (pendingOnly ? " WHERE s.dirty=1" : "")
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        func string(_ column: Int32) -> String? { sqlite3_column_text(statement, column).map { String(cString: $0) } }
        func data(_ column: Int32) -> Data? {
            guard let bytes = sqlite3_column_blob(statement, column) else { return nil }
            return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, column)))
        }
        var result: [SyncWork] = []
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { break }
            guard step == SQLITE_ROW, let id = string(0).flatMap(UUID.init(uuidString:)), let revision = string(1) else { throw failure() }
            let novel = try data(5).map { try JSONDecoder().decode(Novel.self, from: $0) }
            result.append(SyncWork(id: id, revision: revision, novel: novel, base: data(3), serverRevision: string(4), dirty: sqlite3_column_int(statement, 2) != 0))
        }
        return result
    }
    /// Acknowledging an older upload may advance the base but must never clear a newer edit.
    func acknowledgeSync(id: UUID, revision: String, base: Data) throws {
        try syncSQL("UPDATE sync_work SET serverRevision=?,dirty=CASE WHEN revision=? THEN 0 ELSE dirty END,base=? WHERE id=CAST(? AS TEXT)", strings: [revision, revision], blobs: [base, Data(id.uuidString.utf8)])
    }
    /// Incoming data, conflict copies, and the cursor commit together. Replayed pages are idempotent.
    func receiveSync(_ incoming: [SyncWork], token: Data? = nil, localSnapshot: [Novel]? = nil) throws -> [Novel] {
        try execute("BEGIN IMMEDIATE")
        do {
            // A prior autosave may have failed. Persist the current on-screen draft before
            // reading or merging cloud state; never reload an older disk value over that draft.
            if let localSnapshot {
                let persisted = Dictionary(uniqueKeysWithValues: try load().map { ($0.id, $0) })
                for novel in localSnapshot {
                    if let saved = persisted[novel.id], novel.hasSameContent(as: saved) { continue }
                    try write(novel)
                }
            }
            var states = Dictionary(uniqueKeysWithValues: try syncWorks().map { ($0.id, $0) })
            for remote in incoming {
                let local = states[remote.id]
                if local?.serverRevision == remote.revision {
                    try syncSQL("UPDATE sync_work SET base=? WHERE id=CAST(? AS TEXT)", blobs: [remote.base, Data(remote.id.uuidString.utf8)])
                    continue
                }
                if let local, local.dirty, local.revision != remote.revision {
                    if let novel = local.novel, novel != remote.novel {
                        var copy = novel.duplicated()
                        copy.title = L10n.format("%@（競合コピー）", novel.title)
                        try write(copy)
                    } else if local.novel == nil, let novel = remote.novel {
                        var copy = novel.duplicated()
                        copy.title = L10n.format("%@（競合コピー）", novel.title)
                        try write(copy)
                        // Keep the local deletion queued, now conditional on the incoming version.
                        try syncSQL("UPDATE sync_work SET serverRevision=?,base=? WHERE id=CAST(? AS TEXT)", strings: [remote.revision], blobs: [remote.base, Data(remote.id.uuidString.utf8)])
                        continue
                    }
                }
                if let novel = remote.novel { try write(novel, enqueueSync: false) }
                else { try removeWork(remote.id) }
                try syncSQL("INSERT INTO sync_work(id,revision,dirty,serverRevision,base) VALUES(?,?,0,?,?) ON CONFLICT(id) DO UPDATE SET revision=excluded.revision,dirty=0,serverRevision=excluded.serverRevision,base=excluded.base", strings: [remote.id.uuidString, remote.revision, remote.revision], blobs: [remote.base])
                states[remote.id] = remote
            }
            if let token { try setSyncMetadata("changeToken", token) }
            let novels = try load()
            try execute("COMMIT")
            return novels
        } catch { try? execute("ROLLBACK"); throw error }
    }
}
