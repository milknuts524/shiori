"""Exercise the production AppKit reconciliation code from both apps off-screen.
Run from any directory: python3 Tests/VerifyMacCaret.py
"""
from pathlib import Path
import subprocess
import tempfile
workspace = Path(__file__).resolve().parents[2]
checks = r'''
import AppKit
CHECKED_HELPER
@main struct Checks {
 @MainActor static func main() {
  _ = NSApplication.shared
  let scroll = NSTextView.scrollableTextView()
  scroll.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
  let view = scroll.documentView as! NSTextView
  view.font = .systemFont(ofSize: 16)
  let original = (0..<4000).map { "Line \($0): 日本語の長い原稿 👨‍👩‍👧‍👦\n" }.joined()
  view.string = original
  view.setSelectedRange(NSRange(location: 120, length: 4))
  view.string = original + "末尾"
  print("Baseline full replacement moves selection to", view.selectedRange().location,
        "of", (view.string as NSString).length)
  view.string = original
  let sync = MacEditorTextSync(original)
  let editRange = NSRange(location: 120, length: 4)
  view.setSelectedRange(editRange)
  scroll.contentView.scroll(to: NSPoint(x: 0, y: 300))
  let initialOrigin = scroll.contentView.bounds.origin
  for _ in 0..<500 { precondition(!sync.update(original, in: view)) }
  precondition(view.selectedRange() == editRange)
  precondition(scroll.contentView.bounds.origin == initialOrigin)
  // A save/status update with the old unchanged model must not overwrite a live native edit.
  view.insertText("追記", replacementRange: editRange)
  let draft = view.string, caret = view.selectedRange()
  for _ in 0..<500 { precondition(!sync.update(original, in: view)) }
  precondition(view.string == draft && view.selectedRange() == caret)
  precondition(!sync.update(draft, in: view)) // Model echoes the native edit.
  precondition(view.selectedRange() == caret)
  view.setSelectedRange(NSRange(location: 200, length: 12))
  let selection = view.selectedRange(), origin = scroll.contentView.bounds.origin
  precondition(sync.update(draft + "\n外部更新", in: view))
  precondition(view.selectedRange() == selection)
  precondition(scroll.contentView.bounds.origin == origin)
  precondition(sync.update("短い", in: view))
  precondition(view.selectedRange() == NSRange(location: 2, length: 0))
  print("PASS: 1000 save/status refreshes, live draft, caret/selection/viewport preservation, shorter external text")
 }
}
'''
for project in ["Shiori", "SmallWriterPlus"]:
    source_path = workspace / project / "Sources/PositionEditor.swift"
    if not source_path.exists():
        continue
    source = source_path.read_text()
    helper = source.split("// BEGIN MacEditorTextSync", 1)[1].split("// END MacEditorTextSync", 1)[0]
    helper = helper[helper.index("\n"):]
    with tempfile.TemporaryDirectory(prefix="writer-caret-check-") as directory:
        path = Path(directory)
        swift = path / "Check.swift"
        swift.write_text(checks.replace("CHECKED_HELPER", helper))
        subprocess.run(["swiftc", "-parse-as-library", str(swift), "-o", str(path / "check")], check=True)
        print(project, flush=True)
        subprocess.run([str(path / "check")], check=True)
