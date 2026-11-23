import Foundation
import SQLite3

@main struct SyncChecks {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        func database(_ name: String) throws -> LibraryDatabase { try LibraryDatabase(url: root.appendingPathComponent(name + ".sqlite")) }
        let a = try database("a"), b = try database("b")
        let original = Novel(title: "same", chapters: [Chapter(text: "original🌸")], bookmarks: [])
        try a.save(original)
        var first = try a.syncWorks(pendingOnly: true).first!
        precondition(first.novel == original && first.dirty)
        try a.acknowledgeSync(id: first.id, revision: first.revision, base: Data([1]))
        precondition(tryCount(a) == 0)
        first.base = Data([1]); first.dirty = false; first.serverRevision = first.revision
        _ = try b.receiveSync([first], token: Data([1]))
        // Two independent offline edits must both survive.
        var left = original, right = original
        left.chapters[0].text = "left offline 日本語"
        right.chapters[0].text = "right offline 🐈"
        try a.save(left); try b.save(right)
        var remote = try b.syncWorks(pendingOnly: true).first!
        remote.base = Data([2]); remote.dirty = false
        let merged = try a.receiveSync([remote], token: Data([2]))
        precondition(merged.count == 2 && merged.contains(right))
        let conflict = merged.first { $0.id != original.id }!
        precondition(conflict.chapters[0].text == left.chapters[0].text && conflict.chapters[0].id != original.chapters[0].id)
        let replayed = try a.receiveSync([remote], token: Data([2]))
        precondition(Set(replayed) == Set(merged))
        // Receiving the known server version cannot erase a later local draft.
        var newer = right; newer.chapters[0].text = "newest"
        try a.save(newer)
        let noOverwrite = try a.receiveSync([remote])
        precondition(noOverwrite.contains(newer))
        // An acknowledgement for an older upload advances the base, keeping the newer revision dirty.
        let oldRevision = try a.syncWorks().first { $0.id == original.id }!.revision
        newer.chapters[0].text = "newest again"
        try a.save(newer)
        try a.acknowledgeSync(id: original.id, revision: oldRevision, base: Data([3]))
        let stillDirty = try a.syncWorks(pendingOnly: true).first { $0.id == original.id }!
        precondition(stillDirty.novel == newer && stillDirty.base == Data([3]))
        // Local delete versus unseen remote edit preserves the remote text in a new work.
        let d = try database("delete")
        _ = try d.receiveSync([first])
        try d.delete(original.id)
        let deletionMerged = try d.receiveSync([remote], token: Data([4]))
        precondition(deletionMerged.count == 1 && deletionMerged[0].id != original.id && deletionMerged[0].chapters[0].text == right.chapters[0].text)
        let queuedDelete = try d.syncWorks(pendingOnly: true).first { $0.id == original.id }!
        precondition(queuedDelete.novel == nil && queuedDelete.base == remote.base)
        let deletionReplayed = try d.receiveSync([remote])
        precondition(deletionReplayed == deletionMerged)
        // Remote deletion versus a local unsent edit protects that local manuscript.
        let e = try database("remoteDelete")
        _ = try e.receiveSync([first]); try e.save(left)
        let tombstone = SyncWork(id: original.id, revision: UUID().uuidString, novel: nil, base: Data([5]), serverRevision: nil, dirty: false)
        let protected = try e.receiveSync([tombstone])
        precondition(protected.count == 1 && protected[0].id != original.id && protected[0].chapters[0].text == left.chapters[0].text)
        // Full transaction rollback includes copies, originals, and cursor.
        let f = try database("failure")
        _ = try f.receiveSync([first], token: Data([9])); try f.save(left)
        var raw: OpaquePointer?
        precondition(sqlite3_open(root.appendingPathComponent("failure.sqlite").path, &raw) == SQLITE_OK)
        defer { sqlite3_close(raw) }
        precondition(sqlite3_exec(raw, "CREATE TRIGGER reject_copy BEFORE INSERT ON works WHEN NEW.id != '\(original.id.uuidString)' BEGIN SELECT RAISE(ABORT, 'copy failed'); END", nil, nil, nil) == SQLITE_OK)
        do { _ = try f.receiveSync([remote], token: Data([10])); fatalError("Accepted incomplete conflict") } catch {}
        let preserved = try f.load(); precondition(preserved == [left])
        let cursor = try f.syncMetadata("changeToken"); precondition(cursor == Data([9]))
        try f.setSyncMetadata("account", Data("account-A".utf8))
        let reopened = try database("failure")
        let account = try reopened.syncMetadata("account"); precondition(account == Data("account-A".utf8))
        precondition(tryCount(reopened) == 1)
        print("PASS: durable outbox, two-device offline conflict copies, replay, stale acknowledgements, deletion/edit conflicts in both directions, copy IDs, atomic rollback and cursor, restart and account binding")
    }
    static func tryCount(_ database: LibraryDatabase) -> Int { try! database.syncWorks(pendingOnly: true).count }
}
