import Foundation
import CloudKit
import SQLite3

@main struct SyncStoreChecks {
    @MainActor static func main() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("library.sqlite")
        let db = try LibraryDatabase(url: url)
        let work = Novel(title: "local", chapters: [Chapter(text: "local")])
        try db.save(work)
        let store = LibraryStore(databaseURL: url)
        let row = try db.syncWorks().first!
        try db.acknowledgeSync(id: row.id, revision: row.revision, base: Data([1]))
        var incoming = work; incoming.chapters[0].text = "incoming"
        let change = SyncWork(id: work.id, revision: "remote-new", novel: incoming, base: Data([2]), serverRevision: "remote-new", dirty: false)
        let window = UUID()
        store.setComposing(true, window: window)
        do { try await store.syncReceive([change], token: Data([5])); fatalError("Applied over composition") } catch {}
        precondition(store.novels == [work])
        let noCursor = try await store.syncReadMetadata("changeToken"); precondition(noCursor == nil)
        store.setComposing(false, window: window)
        let editor = UUID()
        store.setEditorFocused(editor, true)
        try await store.syncReceive([], token: Data([4]))
        do {
            try await store.syncReceive([change], token: Data([5]))
            fatalError("Applied remote content while editing")
        } catch SyncFailure.busy {}
        precondition(store.novels == [work] && !store.syncApplying)
        let deferredCursor = try await store.syncReadMetadata("changeToken")
        precondition(deferredCursor == Data([4]))
        store.setEditorFocused(editor, false)
        try await store.syncReceive([change], token: Data([5]))
        precondition(store.novels == [incoming])
        store.changed(work.id) // SwiftUI observer for the received value must not re-upload it.
        let noEcho = try await store.syncPending(); precondition(noEcho.isEmpty)
        store.novels[0].chapters[0].text = "new typing"
        store.changed(work.id)
        let pending = try await store.syncPending()
        precondition(pending.count == 1 && pending[0].novel?.chapters[0].text == "new typing")
        // A failed autosave must not let a receive reload stale disk text over the draft.
        let failedURL = directory.appendingPathComponent("failed.sqlite")
        let failedDB = try LibraryDatabase(url: failedURL)
        try failedDB.save(work)
        let failedRow = try failedDB.syncWorks().first!
        try failedDB.acknowledgeSync(id: work.id, revision: failedRow.revision, base: Data([1]))
        let failedStore = LibraryStore(databaseURL: failedURL)
        failedStore.novels[0].chapters[0].text = "must keep unsaved draft"
        failedStore.changed(work.id)
        var raw: OpaquePointer?
        precondition(sqlite3_open(failedURL.path, &raw) == SQLITE_OK)
        defer { sqlite3_close(raw) }
        precondition(sqlite3_exec(raw, "CREATE TRIGGER reject_save BEFORE INSERT ON works BEGIN SELECT RAISE(ABORT, 'disk failure'); END", nil, nil, nil) == SQLITE_OK)
        do { try await failedStore.syncReceive([change], token: Data([6])); fatalError("Applied despite failed draft save") } catch {}
        precondition(failedStore.novels[0].chapters[0].text == "must keep unsaved draft")
        let failedCursor = try failedDB.syncMetadata("changeToken"); precondition(failedCursor == nil)
        precondition(sqlite3_exec(raw, "DROP TRIGGER reject_save", nil, nil, nil) == SQLITE_OK)
        try await failedStore.syncReceive([change], token: Data([6]))
        precondition(failedStore.novels.contains { $0.chapters[0].text == "must keep unsaved draft" })
        precondition(failedStore.novels.contains { $0.chapters[0].text == "incoming" })
        store.syncEnabled = true
        defer { store.syncEnabled = false }
        await store.synchronize() // Unsigned test executable stops at the entitlement guard.
        NotificationCenter.default.post(name: .CKAccountChanged, object: nil)
        for _ in 0..<50 { await Task.yield(); if !store.syncEnabled { break } }
        precondition(!store.syncEnabled && store.novels[0].chapters[0].text == "new typing")
        print("PASS: composition defers remote apply and cursor, retry succeeds, received-value observers do not echo uploads, new edits queue after remote apply")
    }
}
