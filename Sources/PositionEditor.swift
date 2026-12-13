import SwiftUI

enum EditorPreferences {
    static let standardSize = 16.0
    static func migrateStandardSize() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "standardFont16Applied") else { return }
        if defaults.object(forKey: "editorFontSize") == nil || defaults.double(forKey: "editorFontSize") == 18 {
            defaults.set(standardSize, forKey: "editorFontSize")
        }
        defaults.set(true, forKey: "standardFont16Applied")
    }
}

enum InputShortcuts {
    static let defaults = ["「", "」", "…"]
    static func value(at index: Int) -> String {
        UserDefaults.standard.string(forKey: "inputShortcut.\(index)") ?? defaults[index]
    }
    static func save(_ value: String, at index: Int) {
        guard !value.isEmpty, value.count <= 100 else { return }
        UserDefaults.standard.set(value, forKey: "inputShortcut.\(index)")
    }
    static func reset(at index: Int) {
        UserDefaults.standard.removeObject(forKey: "inputShortcut.\(index)")
    }
}

struct EditorJump: Equatable {
    var token = UUID()
    var offset: Int
    var length = 0
}

enum ReadingPosition {
    static func key(_ chapter: UUID) -> String { "reading.\(chapter.uuidString)" }
    static func load(_ chapter: UUID) -> Int { UserDefaults.standard.integer(forKey: key(chapter)) }
    static func save(_ offset: Int, chapter: UUID) { UserDefaults.standard.set(offset, forKey: key(chapter)) }
}

#if os(iOS)
import UIKit
@discardableResult private func activateEditor(_ view: UITextView) -> Bool {
    (view as? IntentTextView)?.permitsFocus = true
    return view.becomeFirstResponder()
}
private final class IntentTextView: UITextView {
    var permitsFocus = false
    override var canBecomeFirstResponder: Bool { permitsFocus && super.canBecomeFirstResponder }
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if event?.type == .touches { permitsFocus = true }
        return super.hitTest(point, with: event)
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        permitsFocus = true
        super.touchesBegan(touches, with: event)
    }
}

struct PositionEditor: UIViewRepresentable {
    @Environment(\.isEnabled) private var isEnabled
    @Binding var text: String
    let chapterID: UUID
    let jump: EditorJump
    var fontSize: Double = 16
    var darkBackground = false
    var chapterStep: ((Int) -> Void)? = nil
    var tracksPosition = true
    var accessibilityID = "chapterEditor"
    var accessibilityName = "章の本文"
    var focusRequest: Binding<UUID?>?
    var compositionChanged: (Bool) -> Void = { _ in }
    var editorFocusChanged: (UUID, Bool) -> Void = { _, _ in }
    let positionChanged: (Int) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UITextView {
        let view = IntentTextView()
        view.font = .systemFont(ofSize: CGFloat(fontSize))
        view.textContainerInset = UIEdgeInsets(top: 12, left: 16, bottom: 24, right: 16)
        view.alwaysBounceVertical = tracksPosition
        view.keyboardDismissMode = .interactive
        view.accessibilityLabel = L10n.text(accessibilityName)
        view.accessibilityIdentifier = accessibilityID
        view.delegate = context.coordinator
        let accessory = UIToolbar()
        accessory.items = [
            context.coordinator.shortcutItem(at: 0),
            context.coordinator.shortcutItem(at: 1),
            context.coordinator.shortcutItem(at: 2),
            UIBarButtonItem(systemItem: .flexibleSpace),
            UIBarButtonItem(title: L10n.text("完了"), style: .done, target: view, action: #selector(UIResponder.resignFirstResponder)),
            UIBarButtonItem(image: UIImage(systemName: "chevron.left"), style: .plain, target: context.coordinator, action: #selector(Coordinator.moveLeft)),
            UIBarButtonItem(image: UIImage(systemName: "chevron.right"), style: .plain, target: context.coordinator, action: #selector(Coordinator.moveRight))
        ]
        accessory.items?[5].accessibilityLabel = L10n.text("カーソルを左へ")
        accessory.items?[6].accessibilityLabel = L10n.text("カーソルを右へ")
        context.coordinator.textView = view
        accessory.sizeToFit()
        view.inputAccessoryView = accessory
        view.text = text
        return view
    }
    static func dismantleUIView(_ view: UITextView, coordinator: Coordinator) {
        coordinator.parent.editorFocusChanged(coordinator.editorID, false)
        coordinator.token = nil
        coordinator.focusToken = nil
    }
    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        if view.isEditable != isEnabled { view.isEditable = isEnabled }
        if view.isUserInteractionEnabled != isEnabled { view.isUserInteractionEnabled = isEnabled }
        if isEnabled, let focusRequest, let request = focusRequest.wrappedValue,
           context.coordinator.focusToken != request {
            context.coordinator.focusToken = request
            DispatchQueue.main.async { [weak view, weak coordinator = context.coordinator] in
                guard coordinator?.focusToken == request, focusRequest.wrappedValue == request,
                      let view, view.isEditable, view.window != nil else { return }
                if activateEditor(view) { focusRequest.wrappedValue = nil }
            }
        }
        context.coordinator.refreshShortcutButtons()
        if view.font?.pointSize != CGFloat(fontSize) { view.font = .systemFont(ofSize: CGFloat(fontSize)) }
        // Never replace marked text while the Japanese IME is composing.
        if view.markedTextRange == nil && view.text != text { view.text = text }
        if context.coordinator.token != jump.token {
            context.coordinator.token = jump.token
            context.coordinator.restoring = true
            let originalText = view.text
            let originalSelection = view.selectedRange
            DispatchQueue.main.async {
                guard context.coordinator.token == jump.token else { return }
                defer { context.coordinator.restoring = false }
                guard !view.isFirstResponder, !view.isTracking, !view.isDragging, view.markedTextRange == nil, view.text == originalText,
                      view.selectedRange == originalSelection else { return }
                let offset = min(max(0, jump.offset), (view.text as NSString).length)
                view.layoutIfNeeded()
                view.selectedRange = NSRange(location: offset, length: min(jump.length, (view.text as NSString).length - offset))
                view.scrollRangeToVisible(NSRange(location: offset, length: 0))
                view.layoutIfNeeded()
                if let target = view.position(from: view.beginningOfDocument, offset: offset) {
                    let y = view.caretRect(for: target).minY - view.textContainerInset.top
                    let maximum = max(-view.adjustedContentInset.top, view.contentSize.height - view.bounds.height + view.adjustedContentInset.bottom)
                    view.setContentOffset(CGPoint(x: 0, y: min(maximum, max(-view.adjustedContentInset.top, y))), animated: false)
                }
            }
        }
    }
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: PositionEditor
        let editorID = UUID()
        var token: UUID?
        var focusToken: UUID?
        var restoring = false
        weak var textView: UITextView?
        private var shortcutButtons: [UIButton] = []
        func shortcutItem(at index: Int) -> UIBarButtonItem {
            let button = UIButton(type: .system)
            button.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
            button.widthAnchor.constraint(equalToConstant: 44).isActive = true
            button.heightAnchor.constraint(equalToConstant: 44).isActive = true
            button.titleLabel?.font = .systemFont(ofSize: 18)
            button.titleLabel?.lineBreakMode = .byTruncatingTail
            button.accessibilityIdentifier = "inputShortcut-\(index)"
            button.accessibilityHint = L10n.text("タップで入力、長押しで登録文字を変更")
            button.addAction(UIAction { [weak self] _ in
                self?.insert(InputShortcuts.value(at: index))
            }, for: .touchUpInside)
            button.menu = UIMenu(children: [
                UIAction(title: L10n.text("登録文字を変更"), image: UIImage(systemName: "pencil")) { [weak self] _ in
                    self?.editShortcut(at: index)
                },
                UIAction(title: L10n.text("初期値に戻す"), image: UIImage(systemName: "arrow.counterclockwise")) { [weak self] _ in
                    InputShortcuts.reset(at: index)
                    self?.refreshShortcutButtons()
                }
            ])
            button.showsMenuAsPrimaryAction = false
            shortcutButtons.append(button)
            refreshShortcutButtons()
            return UIBarButtonItem(customView: button)
        }
        func refreshShortcutButtons() {
            for (index, button) in shortcutButtons.enumerated() {
                let value = InputShortcuts.value(at: index)
                button.setTitle(value.count > 3 ? String(value.prefix(2)) + "…" : value, for: .normal)
                button.accessibilityLabel = value
            }
        }
        private func editShortcut(at index: Int) {
            guard let view = textView else { return }
            view.unmarkText()
            textViewDidChange(view)
            let selection = view.selectedRange
            var responder: UIResponder? = view
            while responder != nil && !(responder is UIViewController) { responder = responder?.next }
            guard let controller = responder as? UIViewController, controller.presentedViewController == nil else { return }
            let alert = UIAlertController(title: L10n.text("登録文字を変更"), message: L10n.text("このボタンで入力する文字を1〜100文字で登録できます。設定はすべての作品で共通です。"), preferredStyle: .alert)
            alert.addTextField { field in
                field.text = InputShortcuts.value(at: index)
                field.placeholder = L10n.text("文字・定型文")
                field.accessibilityIdentifier = "shortcutValue"
                field.clearButtonMode = .whileEditing
                field.autocorrectionType = .no
                field.spellCheckingType = .no
            }
            let restore: () -> Void = { [weak view] in
                DispatchQueue.main.async {
                    guard let view, view.window != nil else { return }
                    let length = (view.text as NSString).length
                    let start = min(selection.location, length)
                    activateEditor(view)
                    view.selectedRange = NSRange(location: start, length: min(selection.length, length - start))
                }
            }
            let save = UIAlertAction(title: L10n.text("保存"), style: .default) { [weak self, weak alert] _ in
                if let value = alert?.textFields?.first?.text { InputShortcuts.save(value, at: index) }
                self?.refreshShortcutButtons()
                restore()
            }
            alert.addAction(UIAlertAction(title: L10n.text("キャンセル"), style: .cancel) { _ in restore() })
            alert.addAction(save)
            alert.preferredAction = save
            alert.textFields?.first?.addAction(UIAction { [weak save] action in
                let value = (action.sender as? UITextField)?.text ?? ""
                save?.isEnabled = !value.isEmpty && value.count <= 100
            }, for: .editingChanged)
            controller.present(alert, animated: true)
        }
        @objc func moveLeft() { moveCursor(.left) }
        @objc func moveRight() { moveCursor(.right) }
        private func moveCursor(_ direction: UITextLayoutDirection) {
            guard let view = textView else { return }
            view.unmarkText()
            textViewDidChange(view)
            guard let range = view.selectedTextRange else { return }
            if !range.isEmpty {
                let endpoint = direction == .left ? range.start : range.end
                view.selectedTextRange = view.textRange(from: endpoint, to: endpoint)
            } else if let target = view.position(from: range.start, in: direction, offset: 1) {
                view.selectedTextRange = view.textRange(from: target, to: target)
            }
            view.scrollRangeToVisible(view.selectedRange)
            textViewDidChangeSelection(view)
        }
        private func insert(_ value: String) {
            guard let view = textView else { return }
            view.unmarkText()
            view.insertText(value)
            textViewDidChange(view)
        }
        init(_ parent: PositionEditor) { self.parent = parent }
        func textViewDidChange(_ view: UITextView) {
            parent.compositionChanged(view.markedTextRange != nil)
            guard view.markedTextRange == nil else { return }
            parent.text = view.text
        }
        func textViewDidBeginEditing(_ view: UITextView) { parent.editorFocusChanged(editorID, true) }
        func textViewDidEndEditing(_ view: UITextView) {
            parent.editorFocusChanged(editorID, false)
            parent.compositionChanged(false)
        }
        func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
            guard let view = scrollView as? UITextView, !view.isFirstResponder,
                  !restoring, let move = parent.chapterStep else { return }
            let top = -view.adjustedContentInset.top
            let bottom = max(top, view.contentSize.height - view.bounds.height + view.adjustedContentInset.bottom)
            if view.contentOffset.y < top - 80 { move(-1) }
            else if view.contentOffset.y > bottom + 80 { move(1) }
        }
        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard !restoring, let view = scrollView as? UITextView, !view.isFirstResponder,
                  let position = view.closestPosition(to: CGPoint(x: view.textContainerInset.left + 5, y: view.contentOffset.y + view.adjustedContentInset.top + view.textContainerInset.top + 2)) else { return }
            let offset = view.offset(from: view.beginningOfDocument, to: position)
            if parent.tracksPosition { ReadingPosition.save(offset, chapter: parent.chapterID) }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, let view, !self.restoring else { return }
                if view.isFirstResponder && view.selectedRange.location != offset { return }
                self.parent.positionChanged(offset)
            }
        }
        func textViewDidChangeSelection(_ view: UITextView) {
            guard !restoring, view.isFirstResponder else { return }
            let offset = view.selectedRange.location
            if parent.tracksPosition { ReadingPosition.save(offset, chapter: parent.chapterID) }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, let view, !self.restoring else { return }
                if view.isFirstResponder && view.selectedRange.location != offset { return }
                self.parent.positionChanged(offset)
            }
        }
    }
}
#else
import AppKit
// BEGIN MacEditorTextSync (also exercised by VerifyMacCaret.py)
private final class MacEditorTextSync {
    private var modelText: String
    private(set) var applying = false
    init(_ text: String) { modelText = text }
    @discardableResult func update(_ model: String, in view: NSTextView) -> Bool {
        // Status/autosave refreshes must not replace a newer native draft with an unchanged model.
        guard !view.hasMarkedText(), model != modelText else { return false }
        modelText = model
        guard view.string != model else { return false }
        let selection = view.selectedRanges.map { $0.rangeValue }
        let origin = view.enclosingScrollView?.contentView.bounds.origin
        applying = true
        defer { applying = false }
        view.string = model
        let length = (model as NSString).length
        let restored = selection.map { range -> NSValue in
            let start = min(range.location, length)
            return NSValue(range: NSRange(location: start, length: min(range.length, length - start)))
        }
        view.setSelectedRanges(restored, affinity: .downstream, stillSelecting: false)
        if let origin, let scroll = view.enclosingScrollView {
            scroll.contentView.scroll(to: origin)
            scroll.reflectScrolledClipView(scroll.contentView)
        }
        return true
    }
}
// END MacEditorTextSync
@discardableResult private func activateEditor(_ view: NSTextView) -> Bool {
    (view as? ManuscriptTextView)?.permitsFocus = true
    return view.window?.makeFirstResponder(view) ?? false
}
private final class ManuscriptTextView: NSTextView {
    var chapterStep: ((Int) -> Void)?
    private var edgePull: CGFloat = 0
    override func scrollWheel(with event: NSEvent) {
        if event.phase == .began { edgePull = 0 }
        if window?.firstResponder !== self, event.hasPreciseScrollingDeltas, let scroll = enclosingScrollView {
            let y = scroll.contentView.bounds.minY
            let bottom = max(0, bounds.height - scroll.contentView.bounds.height)
            if (y <= 1 && event.scrollingDeltaY > 0) || (y >= bottom - 1 && event.scrollingDeltaY < 0) {
                edgePull += event.scrollingDeltaY
            } else if abs(event.scrollingDeltaY) > 0 { edgePull = 0 }
            if event.phase == .ended {
                if edgePull > 80 { chapterStep?(-1) }
                else if edgePull < -80 { chapterStep?(1) }
                edgePull = 0
            }
        }
        super.scrollWheel(with: event)
    }
    var permitsFocus = false
    override var acceptsFirstResponder: Bool { permitsFocus && super.acceptsFirstResponder }
    override func mouseDown(with event: NSEvent) { permitsFocus = true; super.mouseDown(with: event) }
}
struct PositionEditor: NSViewRepresentable {
    @Environment(\.isEnabled) private var isEnabled
    @Binding var text: String
    let chapterID: UUID
    let jump: EditorJump
    var fontSize: Double = 16
    var darkBackground = false
    var chapterStep: ((Int) -> Void)? = nil
    var tracksPosition = true
    var accessibilityID = "chapterEditor"
    var accessibilityName = "章の本文"
    var focusRequest: Binding<UUID?>?
    var compositionChanged: (Bool) -> Void = { _ in }
    var editorFocusChanged: (UUID, Bool) -> Void = { _, _ in }
    let positionChanged: (Int) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = ManuscriptTextView.scrollableTextView()
        let view = scroll.documentView as! NSTextView
        (view as? ManuscriptTextView)?.chapterStep = chapterStep
        view.isRichText = false
        view.allowsUndo = tracksPosition
        view.setAccessibilityIdentifier(accessibilityID)
        view.setAccessibilityLabel(L10n.text(accessibilityName))
        view.font = .systemFont(ofSize: CGFloat(fontSize))
        view.textContainerInset = NSSize(width: 16, height: 12)
        view.string = text
        view.delegate = context.coordinator
        scroll.contentView.postsBoundsChangedNotifications = true
        context.coordinator.observer = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: scroll.contentView, queue: .main) { [weak coordinator = context.coordinator, weak view] _ in
            guard let coordinator, coordinator.active, !coordinator.restoring, !coordinator.textSync.applying, let view, view.window?.firstResponder !== view else { return }
            let offset = view.characterIndexForInsertion(at: NSPoint(x: 20, y: view.visibleRect.minY + 15))
            if coordinator.parent.tracksPosition { ReadingPosition.save(offset, chapter: coordinator.parent.chapterID) }
            DispatchQueue.main.async { [weak coordinator] in
                guard let coordinator, coordinator.active, !coordinator.restoring else { return }
                coordinator.parent.positionChanged(offset)
            }
        }
        return scroll
    }
    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        coordinator.invalidate(scroll)
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard context.coordinator.active else { return }
        context.coordinator.parent = self
        let view = scroll.documentView as! NSTextView
        (view as? ManuscriptTextView)?.chapterStep = chapterStep
        if view.isEditable != isEnabled { view.isEditable = isEnabled }
        if isEnabled, let focusRequest, let request = focusRequest.wrappedValue,
           context.coordinator.focusToken != request {
            context.coordinator.focusToken = request
            DispatchQueue.main.async { [weak view, weak coordinator = context.coordinator] in
                guard coordinator?.active == true, coordinator?.focusToken == request, focusRequest.wrappedValue == request,
                      let view, view.isEditable, let window = view.window else { return }
                if activateEditor(view) { focusRequest.wrappedValue = nil }
            }
        }
        let background: NSColor = darkBackground ? .black : .textBackgroundColor
        let foreground: NSColor = darkBackground ? .white : .textColor
        if view.backgroundColor != background { view.backgroundColor = background }
        if view.textColor != foreground { view.textColor = foreground }
        if view.insertionPointColor != foreground { view.insertionPointColor = foreground }
        if scroll.backgroundColor != background { scroll.backgroundColor = background }
        view.drawsBackground = true
        scroll.drawsBackground = true
        if view.font?.pointSize != CGFloat(fontSize) { view.font = .systemFont(ofSize: CGFloat(fontSize)) }
        if context.coordinator.textSync.update(text, in: view) {
            context.coordinator.manuscriptUndo.removeAllActions()
        }
        if context.coordinator.token != jump.token {
            context.coordinator.token = jump.token
            context.coordinator.restoring = true
            let originalText = view.string
            let originalSelection = view.selectedRange()
            DispatchQueue.main.async {
                guard context.coordinator.active, context.coordinator.token == jump.token else { return }
                defer { context.coordinator.restoring = false }
                guard view.window?.firstResponder !== view, !view.hasMarkedText(), view.string == originalText,
                      view.selectedRange() == originalSelection else { return }
                let offset = min(max(0, jump.offset), (view.string as NSString).length)
                let range = NSRange(location: offset, length: min(jump.length, (view.string as NSString).length - offset))
                view.setSelectedRange(range)
                view.scrollRangeToVisible(range)
                if let layout = view.layoutManager, let container = view.textContainer, range.location < (view.string as NSString).length {
                    layout.ensureLayout(for: container)
                    let glyphs = layout.glyphRange(forCharacterRange: NSRange(location: range.location, length: 1), actualCharacterRange: nil)
                    let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
                    view.scroll(NSPoint(x: 0, y: max(0, rect.minY + view.textContainerOrigin.y - 12)))
                }
            }
        }
    }
    final class Coordinator: NSObject, NSTextViewDelegate {
        private(set) var active = true
        fileprivate let textSync: MacEditorTextSync
        var parent: PositionEditor
        let editorID = UUID()
        var token: UUID?
        var focusToken: UUID?
        var restoring = false
        var observer: NSObjectProtocol?
        let manuscriptUndo = UndoManager()
        func undoManager(for view: NSTextView) -> UndoManager? { view.allowsUndo ? manuscriptUndo : nil }
        init(_ parent: PositionEditor) { self.parent = parent; textSync = MacEditorTextSync(parent.text) }
        func invalidate(_ scroll: NSScrollView) {
            guard active else { return }
            active = false
            token = nil
            if let observer { NotificationCenter.default.removeObserver(observer); self.observer = nil }
            if let view = scroll.documentView as? NSTextView {
                view.delegate = nil
                if let manuscript = view as? ManuscriptTextView {
                    manuscript.chapterStep = nil
                }
            }
            focusToken = nil
            manuscriptUndo.removeAllActions()
            parent.editorFocusChanged(editorID, false)
            parent.compositionChanged(false)
        }
        deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
        func textDidChange(_ notification: Notification) {
            guard active, !textSync.applying, let view = notification.object as? NSTextView else { return }
            parent.compositionChanged(view.hasMarkedText())
            guard !view.hasMarkedText() else { return }
            parent.text = view.string
        }
        func textDidBeginEditing(_ notification: Notification) { if active { parent.editorFocusChanged(editorID, true) } }
        func textDidEndEditing(_ notification: Notification) {
            guard active else { return }
            parent.editorFocusChanged(editorID, false)
            parent.compositionChanged(false)
        }
        func textViewDidChangeSelection(_ notification: Notification) {
            guard active, !restoring, !textSync.applying, let view = notification.object as? NSTextView else { return }
            let offset = view.selectedRange().location
            if parent.tracksPosition { ReadingPosition.save(offset, chapter: parent.chapterID) }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, self.active, let view, !self.restoring else { return }
                if view.window?.firstResponder === view && view.selectedRange().location != offset { return }
                self.parent.positionChanged(offset)
            }
        }
    }
}
#endif
