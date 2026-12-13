import Foundation
import CloudKit
import Security

/// Foreground delta sync. CloudKit never receives the SQLite file, only versioned work snapshots.
@MainActor final class CloudSync {
    static let containerID = "iCloud.com.milknuts.smallwriter"
    private unowned let store: LibraryStore
    private var container: CKContainer?
    private let zoneID = CKRecordZone.ID(zoneName: "SmallWriter", ownerName: CKCurrentUserDefaultName)
    private var running = false
    private var accountGeneration: UInt64 = 0
    private var recheckRequested = false
    private var accountObserver: NSObjectProtocol?
    init(store: LibraryStore) {
        self.store = store
        accountObserver = NotificationCenter.default.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.accountStateChanged() }
        }
    }
    private func accountStateChanged() async {
        accountGeneration &+= 1
        guard store.syncEnabled else { return }
        recheckRequested = true
        store.syncNeedsAttention = true
        store.syncStatus = L10n.text("iCloudを確認しています。オン設定は保持しています。")
        if !running { await run() }
    }

    deinit { if let accountObserver { NotificationCenter.default.removeObserver(accountObserver) } }

    private func checkedContainer() throws -> CKContainer {
        // CKContainer can terminate a process without iCloud entitlements. Unsigned previews stay local.
        #if os(macOS)
        guard let task = SecTaskCreateFromSelf(nil),
              let services = SecTaskCopyValueForEntitlement(task, "com.apple.developer.icloud-services" as CFString, nil) as? [String],
              services.contains("CloudKit") else { throw SyncFailure.configuration }
        #endif
        if let container { return container }
        let result = CKContainer(identifier: Self.containerID)
        container = result
        return result
    }
    private func checkAccount(_ container: CKContainer) async throws -> String {
        guard try await container.accountStatus() == .available else { throw SyncFailure.account }
        let id = try await container.userRecordID().recordName
        if let saved = try await store.syncReadMetadata("account"), String(data: saved, encoding: .utf8) != id { throw SyncFailure.changedAccount }
        return id
    }
    private func verifyAccount(_ expected: String, _ container: CKContainer, generation: UInt64) async throws {
        guard store.syncEnabled, generation == accountGeneration else { throw CancellationError() }
        guard try await checkAccount(container) == expected else { throw SyncFailure.changedAccount }
        guard store.syncEnabled, generation == accountGeneration else { throw CancellationError() }
        try Task.checkCancellation()
    }
    func run() async {
        guard !running, store.syncEnabled, store.ready else { return }
        running = true
        recheckRequested = false
        let generation = accountGeneration
        store.syncNeedsAttention = false
        store.syncRunning = true
        store.syncStatus = L10n.text("iCloudと同期中…")
        defer {
            running = false; store.syncRunning = false
            if recheckRequested, store.syncEnabled {
                Task { @MainActor [weak self] in await self?.run() }
            }
        }
        do {
            let container = try checkedContainer()
            let account = try await checkAccount(container)
            guard store.syncEnabled, generation == accountGeneration else { throw CancellationError() }
            let cloud = container.privateCloudDatabase
            // Bind before sending anything, so another signed-in account can never inherit the outbox.
            if try await store.syncReadMetadata("account") == nil { try await store.syncWriteMetadata("account", Data(account.utf8)) }
            do { _ = try await cloud.recordZone(for: zoneID) }
            catch let error as CKError where error.code == .zoneNotFound {
                guard try await store.syncReadMetadata("zoneReady") == nil else { throw SyncFailure.missingZone }
                try await verifyAccount(account, container, generation: generation)
                _ = try await cloud.save(CKRecordZone(zoneID: zoneID))
            }
            try await store.syncWriteMetadata("zoneReady", Data([1]))
            var token = try await store.syncReadMetadata("changeToken").flatMap { try NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: $0) }
            var deferredFetch = false
            while true {
                try await verifyAccount(account, container, generation: generation)
                let page: (modificationResultsByID: [CKRecord.ID: Result<CKDatabase.RecordZoneChange.Modification, Error>], deletions: [CKDatabase.RecordZoneChange.Deletion], changeToken: CKServerChangeToken, moreComing: Bool)
                do { page = try await cloud.recordZoneChanges(inZoneWith: zoneID, since: token, resultsLimit: 100) }
                catch let error as CKError where error.code == .changeTokenExpired {
                    token = nil
                    try await store.syncWriteMetadata("changeToken", nil)
                    continue
                }
                var changes: [SyncWork] = []
                for result in page.modificationResultsByID.values { changes.append(try decode(result.get().record)) }
                for deletion in page.deletions {
                    guard let id = UUID(uuidString: deletion.recordID.recordName) else { continue }
                    changes.append(SyncWork(id: id, revision: "removed-" + deletion.recordID.recordName, novel: nil, base: nil, serverRevision: nil, dirty: false))
                }
                try await verifyAccount(account, container, generation: generation)
                let cursor = try NSKeyedArchiver.archivedData(withRootObject: page.changeToken, requiringSecureCoding: true)
                do { try await store.syncReceive(changes, token: cursor) }
                catch SyncFailure.busy { deferredFetch = true; break }
                token = page.changeToken
                if !page.moreComing { break }
            }
            let pending = try await store.syncPending()
            for work in pending {
                guard store.syncEnabled else { throw CancellationError() }
                try await verifyAccount(account, container, generation: generation)
                let record = try record(for: work)
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent("SmallWriterSync-" + UUID().uuidString, isDirectory: true)
                defer { try? FileManager.default.removeItem(at: directory) }
                if let novel = work.novel {
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    let url = directory.appendingPathComponent("work.json")
                    try JSONEncoder().encode(novel).write(to: url, options: .atomic)
                    record["payload"] = CKAsset(fileURL: url)
                } else { record["payload"] = nil }
                do {
                    let results = try await cloud.modifyRecords(saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: true)
                    guard let result = results.saveResults[record.recordID] else { throw SyncFailure.invalid }
                    let saved = try result.get()
                    try await verifyAccount(account, container, generation: generation)
                    try await store.syncAcknowledge(work, base: systemFields(saved))
                } catch let error as CKError where error.code == .serverRecordChanged {
                    guard let server = error.serverRecord else { throw error }
                    try await verifyAccount(account, container, generation: generation)
                    try await store.syncReceive([decode(server)], token: nil)
                } catch let error as CKError where error.code == .unknownItem {
                    // A hard-deleted server record is never blindly recreated over an unseen deletion.
                    try await verifyAccount(account, container, generation: generation)
                    try await store.syncReceive([SyncWork(id: work.id, revision: "removed-" + work.id.uuidString, novel: nil, base: nil, serverRevision: nil, dirty: false)], token: nil)
                }
            }
            let remaining = try await store.syncPending().count
            try await verifyAccount(account, container, generation: generation)
            store.syncStatus = remaining == 0 && !deferredFetch ? L10n.text("iCloud同期済み") : L10n.text("iCloud同期待ち")
        } catch is CancellationError { if store.syncEnabled { store.syncStatus = L10n.text("iCloud同期待ち") } }
        catch SyncFailure.busy { if store.syncEnabled { store.syncStatus = L10n.text("入力・保存の完了後に同期を再試行します。") } }
        catch {
            if store.syncEnabled {
                store.syncNeedsAttention = true
                store.syncStatus = L10n.text("iCloud同期はオン・一時停止中。端末の原稿は保持しています。") + "\n" + error.localizedDescription
            }
        }
    }
    private func record(for work: SyncWork) throws -> CKRecord {
        let record: CKRecord
        if let base = work.base {
            let coder = try NSKeyedUnarchiver(forReadingFrom: base)
            coder.requiresSecureCoding = true
            defer { coder.finishDecoding() }
            guard let restored = CKRecord(coder: coder) else { throw SyncFailure.invalid }
            record = restored
        } else { record = CKRecord(recordType: "WriterWork", recordID: CKRecord.ID(recordName: work.id.uuidString, zoneID: zoneID)) }
        record["revision"] = work.revision as CKRecordValue
        record["deleted"] = NSNumber(value: work.novel == nil)
        record["formatVersion"] = NSNumber(value: 1)
        return record
    }
    private func systemFields(_ record: CKRecord) throws -> Data {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        return coder.encodedData
    }
    private func decode(_ record: CKRecord) throws -> SyncWork {
        guard record.recordType == "WriterWork", let id = UUID(uuidString: record.recordID.recordName),
              let revision = record["revision"] as? String, !revision.isEmpty,
              let deleted = record["deleted"] as? NSNumber,
              let version = record["formatVersion"] as? NSNumber, version.intValue == 1 else { throw SyncFailure.invalid }
        var novel: Novel?
        if !deleted.boolValue {
            guard let asset = record["payload"] as? CKAsset, let url = asset.fileURL else { throw SyncFailure.invalid }
            novel = try JSONDecoder().decode(Novel.self, from: Data(contentsOf: url))
            guard novel?.id == id else { throw SyncFailure.invalid }
            // Reuse backup validation for IDs, chapter references, and malformed bookmarks.
            _ = try BackupArchive.decode(BackupArchive(novels: [novel!]).encoded())
        }
        return SyncWork(id: id, revision: revision, novel: novel, base: try systemFields(record), serverRevision: revision, dirty: false)
    }
}

enum SyncFailure: LocalizedError {
    case configuration, account, changedAccount, missingZone, invalid, busy
    var errorDescription: String? {
        switch self {
        case .configuration: return L10n.text("iCloudの署名・コンテナ設定が必要です。Xcodeの設定を確認してください。")
        case .account: return L10n.text("iCloudにサインインし、iCloud Driveを有効にしてください。")
        case .changedAccount: return L10n.text("同期を開始したiCloudアカウントと異なります。元のアカウントへ戻してください。原稿は送信していません。")
        case .missingZone: return L10n.text("iCloudの同期領域が見つかりません。原稿を保護するため同期を停止しました。")
        case .invalid: return L10n.text("同期データを確認できません。アプリの更新とiCloudの状態を確認してください。")
        case .busy: return L10n.text("保存処理の完了後に同期を再試行します。")
        }
    }
}

import SwiftUI
struct CloudSyncView: View {
    @Bindable var store: LibraryStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Label(store.syncIndicatorLabel, systemImage: store.syncSymbol)
                    .accessibilityIdentifier("cloudSyncState")
                Toggle("iCloud同期を有効にする", isOn: $store.syncEnabled)
                    .accessibilityIdentifier("enableCloudSync")
                Text("有効にすると、この端末の作品・本文・資料・しおりを、ご自身のiCloudへ送信し、同じiCloudアカウントの端末間で同期します。読書位置と表示設定は端末ごとです。")
                    .font(.callout)
                Text("オフラインでも端末に保存します。同期はアプリを開いている間に行います。同時編集や削除との競合では、本文を競合コピーとして残します。同期はバックアップの代わりにはなりません。")
                    .font(.callout)
                Text("オン設定は手動でオフにするまで保持します。通信やアカウントの問題では同期だけを一時停止します。")
                    .font(.callout)
                Text(store.syncStatus)
                    .font(.caption).textSelection(.enabled)
                if store.syncRunning { ProgressView() }
                Button("今すぐ同期") { Task { await store.synchronize() } }
                    .disabled(!store.syncEnabled || store.syncRunning)
                    .accessibilityIdentifier("syncNow")
            }
            .formStyle(.grouped)
            .navigationTitle("iCloud同期")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
            .onChange(of: store.syncEnabled) { if store.syncEnabled { Task { await store.synchronize() } } }
        }
        #if os(macOS)
        .frame(minWidth: 320, idealWidth: 480, minHeight: 400)
        #endif
    }
}
