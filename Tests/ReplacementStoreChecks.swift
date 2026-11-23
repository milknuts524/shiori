import Foundation
import SQLite3

@main struct ReplacementStoreChecks {
    @MainActor static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("library.sqlite")
        let original = Novel(title: "safe", chapters: [Chapter(text: "cat cat")])
        let db = try LibraryDatabase(url: url)
        try db.save(original)
        let store = LibraryStore(databaseURL: url)
        let plan = LibraryReplacement.plan(in: store.novels, query: "cat", replacement: "dog", scope: .library, workID: nil, chapterID: nil, includeNotes: false)
        try await store.applyReplacement(plan)
        // SwiftUI's onChange reports committed values; this must preserve the undo.
        store.changed(original.id)
        precondition(store.canUndoReplacement)
        let saved = try db.load()
        precondition(saved == plan.after)
        try await store.undoReplacement()
        store.changed(original.id)
        precondition(!store.canUndoReplacement && store.novels == [original])
        let undone = try db.load()
        precondition(undone == [original])
        store.novels[0].chapters[0].text = "new draft"
        store.changed(original.id)
        do { try await store.applyReplacement(plan); fatalError("Stale plan accepted") } catch {}
        precondition(store.novels[0].chapters[0].text == "new draft")
        store.flush()
        // Queue barrier through a new valid replacement completes pending autosave first.
        let fresh = LibraryReplacement.plan(in: store.novels, query: "draft", replacement: "text", scope: .library, workID: nil, chapterID: nil, includeNotes: false)
        try await store.applyReplacement(fresh)
        store.novels[0].chapters[0].text += " edited"
        store.changed(original.id)
        precondition(!store.canUndoReplacement)
        store.flush()
        let failingURL = root.appendingPathComponent("failing.sqlite")
        let second = original.duplicated()
        let failingDB = try LibraryDatabase(url: failingURL)
        try failingDB.save([original, second])
        let failingStore = LibraryStore(databaseURL: failingURL)
        var connection: OpaquePointer?
        precondition(sqlite3_open(failingURL.path, &connection) == SQLITE_OK)
        defer { sqlite3_close(connection) }
        let sql = "CREATE TRIGGER reject_replacement BEFORE INSERT ON works WHEN NEW.id = '\(second.id.uuidString)' BEGIN SELECT RAISE(ABORT, 'test failure'); END"
        precondition(sqlite3_exec(connection, sql, nil, nil, nil) == SQLITE_OK)
        let failurePlan = LibraryReplacement.plan(in: failingStore.novels, query: "cat", replacement: "dog", scope: .library, workID: nil, chapterID: nil, includeNotes: false)
        do { try await failingStore.applyReplacement(failurePlan); fatalError("Failed batch accepted") } catch {}
        precondition(Set(failingStore.novels) == Set([original, second]))
        let unchanged = try failingDB.load()
        precondition(Set(unchanged) == Set([original, second]) && !failingStore.canUndoReplacement)
        print("PASS: replacement commit/reopen, observer-safe undo, stale plan rejection, queued autosave ordering, edit invalidates undo, failed multi-work replacement rolls back disk and memory")
    }
}
