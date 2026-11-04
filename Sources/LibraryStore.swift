import SwiftUI
import Observation

@MainActor @Observable final class LibraryStore {
    var novels: [Novel] = []
    var status = L10n.text("ローカル保存")
    var errorMessage: String?
    var ready = false
    private var database: LibraryDatabase?
    private let queue = DispatchQueue(label: "Shiori.storage", qos: .userInitiated)
    private var pending: Task<Void, Never>?
    private var dirty: Set<UUID> = []
    private var revision = 0

    init() {
        do {
            let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let database = try LibraryDatabase(url: root.appendingPathComponent("Shiori/library.sqlite"))
            novels = try database.load()
            self.database = database
            ready = true
        } catch { errorMessage = L10n.text("保存データを開けませんでした。既存データは上書きしません。") + "\n" + error.localizedDescription }
    }
    func create() -> UUID {
        let novel = Novel()
        novels.insert(novel, at: 0)
        changed(novel.id)
        flush()
        return novel.id
    }
    func duplicate(_ id: UUID) -> UUID? {
        guard ready, let source = novels.first(where: { $0.id == id }) else { return nil }
        let copy = source.duplicated()
        novels.insert(copy, at: 0)
        changed(copy.id)
        flush()
        return copy.id
    }
    func changed(_ id: UUID) {
        guard ready else { return }
        dirty.insert(id)
        revision += 1
        status = L10n.text("未保存")
        pending?.cancel()
        pending = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            self?.flush()
        }
    }
    func flush() {
        pending?.cancel()
        guard let database, !dirty.isEmpty else { return }
        let snapshots = novels.filter { dirty.contains($0.id) }.map { novel in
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
