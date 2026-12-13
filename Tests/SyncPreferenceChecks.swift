import Foundation
import CloudKit
#if os(macOS)
import AppKit
#endif
@main struct SyncPreferenceChecks {
 @MainActor static func main() async throws {
  #if os(macOS)
  for symbol in ["icloud.slash", "icloud.fill", "arrow.triangle.2.circlepath.icloud", "exclamationmark.icloud"] {
   precondition(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil)
  }
  #endif
  // This executable has a unique preference domain; it never opens the user's library or CloudKit.
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory); UserDefaults.standard.removeObject(forKey: "cloudSyncEnabled") }
  let store = LibraryStore(databaseURL: directory.appendingPathComponent("test.sqlite"))
  store.ready = false // Notification checks must not contact CloudKit in this regression test.
  store.syncEnabled = true
  let sync = CloudSync(store: store)
  for _ in 0..<20 {
   NotificationCenter.default.post(name: .CKAccountChanged, object: nil)
   try await Task.sleep(for: .milliseconds(5))
   precondition(store.syncEnabled && UserDefaults.standard.bool(forKey: "cloudSyncEnabled"))
  }
  precondition(store.syncNeedsAttention && store.syncSymbol == "exclamationmark.icloud")
  let reopened = LibraryStore(databaseURL: directory.appendingPathComponent("reopened.sqlite"))
  precondition(reopened.syncEnabled && reopened.syncSymbol == "icloud.fill")
  precondition(reopened.syncStatus != L10n.text("iCloud同期はオフ"))
  store.syncRunning = true; precondition(store.syncSymbol == "arrow.triangle.2.circlepath.icloud")
  store.syncRunning = false
  store.syncEnabled = false
  NotificationCenter.default.post(name: .CKAccountChanged, object: nil)
  try await Task.sleep(for: .milliseconds(5))
  precondition(!store.syncEnabled && !store.syncNeedsAttention && store.syncSymbol == "icloud.slash")
  precondition(!UserDefaults.standard.bool(forKey: "cloudSyncEnabled"))
  withExtendedLifetime(sync) {}
  print("PASS: repeated CKAccountChanged preserves opt-in, persistence/reopen, off remains off, state icons")
 }
}
