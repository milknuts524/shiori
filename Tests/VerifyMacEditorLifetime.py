"""Regression checks for production Mac editor coordinators after chapter teardown."""
from pathlib import Path
import subprocess
import tempfile
workspace = Path(__file__).resolve().parents[2]
checks = r'''
import SwiftUI
import AppKit
enum L10n { static func text(_ value: String) -> String { value } }
struct PrivacyScreen: ViewModifier { func body(content: Content) -> some View { content } }
PRODUCTION_SOURCE
@main struct LifetimeChecks {
 @MainActor static func main() {
  _ = NSApplication.shared
  for _ in 0..<100 {
   var body = "Original chapter", writes = 0, positions = 0, ended = 0, observed = 0
   let editor = EDITOR_TYPE(text: Binding(get: { body }, set: { body = $0; writes += 1 }),
      chapterID: UUID(), jump: EditorJump(offset: 0), tracksPosition: false,
      editorFocusChanged: { _, focused in if !focused { ended += 1 } },
      positionChanged: { _ in positions += 1 })
   let coordinator = editor.makeCoordinator()
   let scroll = NSTextView.scrollableTextView()
   let view = scroll.documentView as! NSTextView
   view.string = "Typed draft"
   coordinator.textDidChange(Notification(name: NSText.didChangeNotification, object: view))
   precondition(writes == 1 && body == "Typed draft")
   view.delegate = coordinator
   view.setSelectedRange(NSRange(location: 2, length: 0))
   coordinator.textViewDidChangeSelection(Notification(name: NSTextView.didChangeSelectionNotification, object: view))
   coordinator.observer = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: scroll.contentView, queue: .main) { _ in observed += 1 }
   coordinator.invalidate(scroll)
   precondition(!coordinator.active && view.delegate == nil && coordinator.observer == nil)
   coordinator.invalidate(scroll)
   precondition(ended == 1)
   view.string = "Late notification from the old chapter"
   coordinator.textDidChange(Notification(name: NSText.didChangeNotification, object: view))
   coordinator.textViewDidChangeSelection(Notification(name: NSTextView.didChangeSelectionNotification, object: view))
   coordinator.textDidBeginEditing(Notification(name: NSText.didBeginEditingNotification, object: view))
   NotificationCenter.default.post(name: NSView.boundsDidChangeNotification, object: scroll.contentView)
   RunLoop.main.run(until: Date().addingTimeInterval(0.01))
   precondition(writes == 1 && body == "Typed draft" && positions == 0 && observed == 0)
  }
  print("PASS: 100 editor lifetimes; detached delegates/observers, cancelled stale selection callbacks, no writes after teardown")
 }
}
'''
for project, editor in [("Shiori", "PositionEditor"), ("SmallWriterPlus", "MacPositionEditorNative")]:
    path = workspace / project / "Sources/PositionEditor.swift"
    if not path.exists():
        continue
    source = checks.replace("PRODUCTION_SOURCE", path.read_text()).replace("EDITOR_TYPE", editor)
    with tempfile.TemporaryDirectory(prefix="writer-lifetime-check-") as directory:
        temp = Path(directory)
        swift = temp / "Checks.swift"
        swift.write_text(source)
        subprocess.run(["swiftc", "-parse-as-library", str(swift), "-o", str(temp / "check")], check=True)
        print(project, flush=True)
        subprocess.run([str(temp / "check")], check=True)
