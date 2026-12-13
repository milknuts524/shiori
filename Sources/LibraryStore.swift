import SwiftUI
import Observation

@MainActor @Observable final class LibraryStore {
    var novels: [Novel] = []
    var status = L10n.text("ローカル保存")
    var errorMessage: String?
    var ready = false
    var syncEnabled = UserDefaults.standard.bool(forKey: "cloudSyncEnabled") {
        didSet {
            UserDefaults.standard.set(syncEnabled, forKey: "cloudSyncEnabled")
            syncNeedsAttention = false
            syncStatus = L10n.text(syncEnabled ? "iCloud同期待ち" : "iCloud同期はオフ")
        }
    }
    var syncNeedsAttention = false
    var syncSymbol: String {
        if !syncEnabled { return "icloud.slash" }
        if syncRunning { return "arrow.triangle.2.circlepath.icloud" }
        return syncNeedsAttention ? "exclamationmark.icloud" : "icloud.fill"
    }
    var syncIndicatorLabel: String {
        if !syncEnabled { return L10n.text("iCloud同期：オフ") }
        if syncRunning { return L10n.text("iCloud同期：オン・同期中") }
        return L10n.text(syncNeedsAttention ? "iCloud同期：オン・確認が必要" : "iCloud同期：オン")
    }
    var syncStatus = L10n.text(UserDefaults.standard.bool(forKey: "cloudSyncEnabled") ? "iCloud同期待ち" : "iCloud同期はオフ")
    var syncRunning = false
    private(set) var syncApplying = false
    @ObservationIgnored private var focusedEditors: Set<UUID> = []
    func setEditorFocused(_ editor: UUID, _ focused: Bool) {
        if focused { focusedEditors.insert(editor) } else { focusedEditors.remove(editor) }
    }
    @ObservationIgnored private var composingWindows: Set<UUID> = []
    func setComposing(_ active: Bool, window: UUID) {
        if active { composingWindows.insert(window) } else { composingWindows.remove(window) }
    }
    @ObservationIgnored private var cloudSync: CloudSync?
    func synchronize() async {
        guard syncEnabled, ready else { return }
        if cloudSync == nil { cloudSync = CloudSync(store: self) }
        await cloudSync?.run()
    }
    private func syncAccess<T>(_ operation: @escaping (LibraryDatabase) throws -> T) async throws -> T {
        guard let database else { throw SyncFailure.busy }
        return try await withCheckedThrowingContinuation { continuation in
            queue.async { do { continuation.resume(returning: try operation(database)) } catch { continuation.resume(throwing: error) } }
        }
    }
    func syncReadMetadata(_ key: String) async throws -> Data? { try await syncAccess { try $0.syncMetadata(key) } }
    func syncWriteMetadata(_ key: String, _ data: Data?) async throws { try await syncAccess { try $0.setSyncMetadata(key, data) } }
    func syncPending() async throws -> [SyncWork] {
        flush()
        return try await syncAccess { try $0.syncWorks(pendingOnly: true) }
    }
    func syncAcknowledge(_ work: SyncWork, base: Data) async throws {
        try await syncAccess { try $0.acknowledgeSync(id: work.id, revision: work.revision, base: base) }
    }
    func syncReceive(_ records: [SyncWork], token: Data?) async throws {
        // An empty fetch can advance its cursor without touching the editor or draft.
        if records.isEmpty {
            if let token { try await syncWriteMetadata("changeToken", token) }
            return
        }
        guard focusedEditors.isEmpty, composingWindows.isEmpty, !syncApplying, !replacing, !restoring, deleting.isEmpty else { throw SyncFailure.busy }
        syncApplying = true
        defer { syncApplying = false }
        flush()
        let snapshot = novels
        let loaded = try await syncAccess { try $0.receiveSync(records, token: token, localSnapshot: snapshot) }
        if Set(loaded) != Set(novels) {
            replacementUndo = nil
            replacementSaved = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
            novels = loaded
            revision += 1
        }
    }
    private(set) var restoring = false
    private(set) var replacing = false
    private var replacementUndo: ReplacementPlan?
    private var replacementSaved: [UUID: Novel] = [:]
    var canUndoReplacement: Bool { replacementUndo != nil && !replacing }
    private(set) var deleting: Set<UUID> = []
    private var database: LibraryDatabase?
    private let queue = DispatchQueue(label: "Shiori.storage", qos: .userInitiated)
    private var pending: Task<Void, Never>?
    private var dirty: Set<UUID> = []
    private var revision = 0

    init(databaseURL: URL? = nil) {
        do {
            let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let database = try LibraryDatabase(url: databaseURL ?? root.appendingPathComponent("Shiori/library.sqlite"))
            novels = try database.load()
            self.database = database
            ready = true
        } catch { errorMessage = L10n.text("保存データを開けませんでした。既存データは上書きしません。") + "\n" + error.localizedDescription }
    }
    func create() -> UUID {
        guard !syncApplying, !replacing else { return novels.first?.id ?? UUID() }
        let novel = Novel()
        novels.insert(novel, at: 0)
        changed(novel.id)
        flush()
        return novel.id
    }
    func duplicate(_ id: UUID) -> UUID? {
        guard !syncApplying, !replacing, ready, let source = novels.first(where: { $0.id == id }) else { return nil }
        let copy = source.duplicated()
        novels.insert(copy, at: 0)
        changed(copy.id)
        flush()
        return copy.id
    }
    func restore(from url: URL) async throws -> [Novel] {
        guard !syncApplying, !replacing, ready, let database, !restoring else { throw BackupError.storageUnavailable }
        replacementUndo = nil
        restoring = true
        defer { restoring = false }
        let restored = try await Task.detached(priority: .userInitiated) {
            try BackupArchive.read(from: url).restoredCopies()
        }.value
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do { try database.save(restored); continuation.resume() }
                catch { continuation.resume(throwing: error) }
            }
        }
        novels.insert(contentsOf: restored, at: 0)
        if syncEnabled { syncStatus = L10n.text("iCloud同期待ち") }
        return restored
    }
    func delete(_ id: UUID) {
        guard !syncApplying, !replacing, ready, let database, novels.contains(where: { $0.id == id }), !deleting.contains(id) else { return }
        flush()
        replacementUndo = nil
        deleting.insert(id)
        if syncEnabled { syncStatus = L10n.text("iCloud同期待ち") }
        // The same serial queue orders deletion after every already-enqueued save.
        queue.async {
            do {
                try database.delete(id)
                Task { @MainActor in
                    if let novel = self.novels.first(where: { $0.id == id }) {
                        for chapter in novel.chapters { UserDefaults.standard.removeObject(forKey: "reading." + chapter.id.uuidString) }
                    }
                    self.novels.removeAll { $0.id == id }
                    self.dirty.remove(id)
                    self.deleting.remove(id)
                    UserDefaults.standard.removeObject(forKey: "lastChapter." + id.uuidString)
                    if UserDefaults.standard.string(forKey: "lastNovel") == id.uuidString { UserDefaults.standard.removeObject(forKey: "lastNovel") }
                }
            } catch {
                let message = error.localizedDescription
                Task { @MainActor in
                    self.deleting.remove(id)
                    self.changed(id)
                    self.errorMessage = L10n.text("作品を削除できませんでした。作品は一覧に保持しています。もう一度お試しください。") + "\n" + message
                }
            }
        }
    }
    func changed(_ id: UUID) {
        guard ready, !deleting.contains(id), novels.contains(where: { $0.id == id }) else { return }
        if let saved = replacementSaved[id], novels.first(where: { $0.id == id }) == saved { return }
        replacementSaved.removeAll()
        replacementUndo = nil
        dirty.insert(id)
        if syncEnabled { syncStatus = L10n.text("iCloud同期待ち") }
        revision += 1
        status = L10n.text("未保存")
        pending?.cancel()
        pending = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            self?.flush()
        }
    }
    func applyReplacement(_ plan: ReplacementPlan, undoing: Bool = false) async throws {
        guard ready, let database, !syncApplying, !replacing, !restoring, deleting.isEmpty,
              !plan.after.isEmpty,
              plan.before.allSatisfy({ old in novels.first(where: { $0.id == old.id }) == old }) else {
            throw NSError(domain: "Replacement", code: 1, userInfo: [NSLocalizedDescriptionKey: L10n.text("内容が変わりました。検索し直してください。")])
        }
        flush()
        replacing = true
        defer { replacing = false }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do { try database.save(plan.after); continuation.resume() }
                catch { continuation.resume(throwing: error) }
            }
        }
        replacementSaved.removeAll()
        for novel in plan.after {
            replacementSaved[novel.id] = novel
            if let index = novels.firstIndex(where: { $0.id == novel.id }) { novels[index] = novel }
            dirty.remove(novel.id)
        }
        revision += 1
        replacementUndo = undoing ? nil : plan
        if syncEnabled { syncStatus = L10n.text("iCloud同期待ち") }
        status = L10n.text("保存済み · この端末")
    }
    func undoReplacement() async throws {
        guard let plan = replacementUndo else { return }
        try await applyReplacement(ReplacementPlan(before: plan.after, after: plan.before, count: plan.count), undoing: true)
    }
    func flush() {
        pending?.cancel()
        guard let database, !dirty.isEmpty else { return }
        let snapshots = novels.filter { dirty.contains($0.id) && !deleting.contains($0.id) }.map { novel in
            var snapshot = novel
            snapshot.modified = Date()
            return snapshot
        }
        dirty.removeAll()
        let savedRevision = revision
        status = L10n.text("保存中…")
        queue.async {
            do {
                for novel in snapshots { try database.save(novel) }
                Task { @MainActor in
                    if self.revision == savedRevision && self.dirty.isEmpty { self.status = L10n.text("保存済み · この端末") }
                }
            } catch {
                let message = error.localizedDescription
                Task { @MainActor in
                    self.dirty.formUnion(snapshots.map(\.id))
                    self.status = L10n.text("保存に失敗")
                    self.errorMessage = L10n.text("保存できませんでした。本文は画面に保持しています。再試行してください。") + "\n" + message
                }
            }
        }
    }
}
