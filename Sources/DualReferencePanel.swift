import SwiftUI

/// Choices are device-local. Both panes edit the work's existing notes, not copies.
struct DualReferencePanel: View {
    @Binding var novel: Novel
    let fontSize: Double
    let flush: () -> Void
    let compositionChanged: (Bool) -> Void
    let editorFocusChanged: (UUID, Bool) -> Void
    let searchTarget: SearchHit?
    @State private var searchPane = "top"
    @AppStorage("dualReference.top") private var top = "プロット"
    @AppStorage("dualReference.bottom") private var bottom = "メモ"
    var body: some View {
        VStack(spacing: 0) {
            pane(selection: $top, position: "top", label: "上の資料")
            Divider()
            pane(selection: $bottom, position: "bottom", label: "下の資料")
        }
        .onAppear { routeSearch() }
        .onChange(of: searchTarget) { routeSearch() }
    }
    private func pane(selection: Binding<String>, position: String, label: String) -> some View {
        NoteReferencePane(text: content(selection.wrappedValue), workID: novel.id,
                          selection: selection, position: position, label: label,
                          fontSize: fontSize, flush: flush, compositionChanged: compositionChanged,
                          editorFocusChanged: editorFocusChanged,
                          hit: searchPane == position && searchTarget?.field == selection.wrappedValue ? searchTarget : nil)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func routeSearch() {
        guard let hit = searchTarget, hit.novelID == novel.id, ["プロット", "アイデア", "メモ"].contains(hit.field) else { return }
        if top == hit.field { searchPane = "top" }
        else if bottom == hit.field { searchPane = "bottom" }
        else { searchPane = "top"; top = hit.field }
    }
    private func content(_ kind: String) -> Binding<String> {
        Binding(get: {
            switch kind { case "プロット": novel.writingNotes?.plot ?? ""
            case "アイデア": novel.writingNotes?.ideas ?? ""
            default: novel.writingNotes?.memo ?? "" }
        }, set: { value in
            if novel.writingNotes == nil { novel.writingNotes = WritingNotes() }
            switch kind { case "プロット": novel.writingNotes?.plot = value
            case "アイデア": novel.writingNotes?.ideas = value
            default: novel.writingNotes?.memo = value }
        })
    }
}
private struct NoteReferencePane: View {
    @Binding var text: String
    let workID: UUID
    @Binding var selection: String
    let position: String
    let label: String
    let fontSize: Double
    let flush: () -> Void
    let compositionChanged: (Bool) -> Void
    let editorFocusChanged: (UUID, Bool) -> Void
    let hit: SearchHit?
    @State private var jump = EditorJump(offset: 0)
    var body: some View {
        VStack(spacing: 0) {
            Picker(LocalizedStringKey(label), selection: $selection) {
                ForEach(["プロット", "アイデア", "メモ"], id: \.self) { Text(LocalizedStringKey($0)).tag($0) }
            }
            .pickerStyle(.menu).padding(8).accessibilityIdentifier("referencePicker-" + position)
            Divider()
            PositionEditor(text: $text, chapterID: workID, jump: jump, fontSize: fontSize,
                           tracksPosition: false, accessibilityID: "referenceEditor-" + position,
                           accessibilityName: selection, compositionChanged: compositionChanged,
                           editorFocusChanged: editorFocusChanged) { _ in }
                .id(selection)
            Text(L10n.format("%@ · %d文字", L10n.text(selection), text.count))
                .font(.caption).foregroundStyle(.secondary).padding(6)
        }
        .onAppear { updateJump() }
        .onChange(of: selection) { flush(); updateJump() }
        .onChange(of: hit) { updateJump() }
        .onDisappear { flush() }
    }
    private func updateJump() {
        jump = EditorJump(offset: hit?.offset ?? 0, length: hit?.length ?? 0)
    }
}
