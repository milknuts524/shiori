import SwiftUI

struct EditorJump: Equatable {
    var token = UUID()
    var offset: Int
}

enum ReadingPosition {
    static func key(_ chapter: UUID) -> String { "reading.\(chapter.uuidString)" }
    static func load(_ chapter: UUID) -> Int { UserDefaults.standard.integer(forKey: key(chapter)) }
    static func save(_ offset: Int, chapter: UUID) { UserDefaults.standard.set(offset, forKey: key(chapter)) }
}

#if os(iOS)
import UIKit
struct PositionEditor: UIViewRepresentable {
    @Binding var text: String
    let chapterID: UUID
    let jump: EditorJump
    var fontSize: Double = 18
    let positionChanged: (Int) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.font = .systemFont(ofSize: CGFloat(fontSize))
        view.textContainerInset = UIEdgeInsets(top: 12, left: 16, bottom: 24, right: 16)
        view.keyboardDismissMode = .interactive
        view.accessibilityLabel = "章の本文"
        view.accessibilityIdentifier = "chapterEditor"
        view.delegate = context.coordinator
        let accessory = UIToolbar()
        accessory.items = [
            UIBarButtonItem(systemItem: .flexibleSpace),
            UIBarButtonItem(title: "完了", style: .done, target: view, action: #selector(UIResponder.resignFirstResponder))
        ]
        accessory.sizeToFit()
        view.inputAccessoryView = accessory
        view.text = text
        return view
    }
    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        if view.font?.pointSize != CGFloat(fontSize) { view.font = .systemFont(ofSize: CGFloat(fontSize)) }
        // Never replace marked text while the Japanese IME is composing.
        if view.markedTextRange == nil && view.text != text { view.text = text }
        if context.coordinator.token != jump.token {
            context.coordinator.token = jump.token
            context.coordinator.restoring = true
            DispatchQueue.main.async {
                let offset = min(max(0, jump.offset), (view.text as NSString).length)
                view.layoutIfNeeded()
                view.selectedRange = NSRange(location: offset, length: 0)
                view.scrollRangeToVisible(NSRange(location: offset, length: 0))
                view.layoutIfNeeded()
                if let target = view.position(from: view.beginningOfDocument, offset: offset) {
                    let y = view.caretRect(for: target).minY - view.textContainerInset.top
                    let maximum = max(-view.adjustedContentInset.top, view.contentSize.height - view.bounds.height + view.adjustedContentInset.bottom)
                    view.setContentOffset(CGPoint(x: 0, y: min(maximum, max(-view.adjustedContentInset.top, y))), animated: false)
                }
                context.coordinator.restoring = false
            }
        }
    }
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: PositionEditor
        var token: UUID?
        var restoring = false
        init(_ parent: PositionEditor) { self.parent = parent }
        func textViewDidChange(_ view: UITextView) {
            guard view.markedTextRange == nil else { return }
            parent.text = view.text
        }
        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard !restoring, let view = scrollView as? UITextView,
                  let position = view.closestPosition(to: CGPoint(x: view.textContainerInset.left + 5, y: view.contentOffset.y + view.adjustedContentInset.top + view.textContainerInset.top + 2)) else { return }
            let offset = view.offset(from: view.beginningOfDocument, to: position)
            ReadingPosition.save(offset, chapter: parent.chapterID)
            DispatchQueue.main.async { self.parent.positionChanged(offset) }
        }
        func textViewDidChangeSelection(_ view: UITextView) {
            guard !restoring, view.isFirstResponder else { return }
            let offset = view.selectedRange.location
            ReadingPosition.save(offset, chapter: parent.chapterID)
            DispatchQueue.main.async { self.parent.positionChanged(offset) }
        }
    }
}
#else
import AppKit
struct PositionEditor: NSViewRepresentable {
    @Binding var text: String
    let chapterID: UUID
    let jump: EditorJump
    var fontSize: Double = 18
    let positionChanged: (Int) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let view = scroll.documentView as! NSTextView
        view.isRichText = false
        view.font = .systemFont(ofSize: CGFloat(fontSize))
        view.textContainerInset = NSSize(width: 16, height: 12)
        view.string = text
        view.delegate = context.coordinator
        scroll.contentView.postsBoundsChangedNotifications = true
        context.coordinator.observer = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: scroll.contentView, queue: .main) { [weak coordinator = context.coordinator, weak view] _ in
            guard let coordinator, !coordinator.restoring, let view else { return }
            let offset = view.characterIndexForInsertion(at: NSPoint(x: 20, y: view.visibleRect.minY + 15))
            ReadingPosition.save(offset, chapter: coordinator.parent.chapterID)
            DispatchQueue.main.async { coordinator.parent.positionChanged(offset) }
        }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        let view = scroll.documentView as! NSTextView
        if view.font?.pointSize != CGFloat(fontSize) { view.font = .systemFont(ofSize: CGFloat(fontSize)) }
        if !view.hasMarkedText() && view.string != text { view.string = text }
        if context.coordinator.token != jump.token {
            context.coordinator.token = jump.token
            context.coordinator.restoring = true
            DispatchQueue.main.async {
                let range = NSRange(location: min(max(0, jump.offset), (view.string as NSString).length), length: 0)
                view.setSelectedRange(range)
                view.scrollRangeToVisible(range)
                if let layout = view.layoutManager, let container = view.textContainer, range.location < (view.string as NSString).length {
                    layout.ensureLayout(for: container)
                    let glyphs = layout.glyphRange(forCharacterRange: NSRange(location: range.location, length: 1), actualCharacterRange: nil)
                    let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
                    view.scroll(NSPoint(x: 0, y: max(0, rect.minY + view.textContainerOrigin.y - 12)))
                }
                context.coordinator.restoring = false
            }
        }
    }
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PositionEditor
        var token: UUID?
        var restoring = false
        var observer: NSObjectProtocol?
        init(_ parent: PositionEditor) { self.parent = parent }
        deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView, !view.hasMarkedText() else { return }
            parent.text = view.string
        }
        func textViewDidChangeSelection(_ notification: Notification) {
            guard !restoring, let view = notification.object as? NSTextView else { return }
            let offset = view.selectedRange().location
            ReadingPosition.save(offset, chapter: parent.chapterID)
            DispatchQueue.main.async { self.parent.positionChanged(offset) }
        }
    }
}
#endif
