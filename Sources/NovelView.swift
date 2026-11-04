import SwiftUI
import UniformTypeIdentifiers

struct PlainTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        self.text = text
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}

struct NovelView: View {
    @Binding var novel: Novel
    let status: String
    let changed: () -> Void
    let flush: () -> Void
    let duplicate: () -> Void
    let searchTarget: SearchHit?
    let openSearch: () -> Void
    @State private var chapterID: UUID?
    @State private var jump = EditorJump(offset: 0)
    @State private var position = 0
    @State private var showingBookmarks = false
    @State private var showingInfo = false
    @State private var showingChapters = false
    @State private var activeTab = "執筆"
    @State private var pendingChapterSearch: SearchHit?
    @State private var notesJump = EditorJump(offset: 0)
    @AppStorage("editorFontSize") private var editorFontSize = 16.0
    @State private var exporting = false
    @State private var exportError: String?
    private var index: Int? { novel.chapters.firstIndex { $0.id == chapterID } }
    private var chapterKey: String { "lastChapter.\(novel.id.uuidString)" }
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                ClearTitleField(label: "作品名", text: $novel.title, identifier: "novelTitle").font(.headline)
                if activeTab == "執筆" {
                HStack {
                    Picker("章", selection: $chapterID) {
                        ForEach(novel.chapters) { chapter in Text(chapter.title.isEmpty ? L10n.text("無題の章") : chapter.title).tag(Optional(chapter.id)) }
                    }.accessibilityIdentifier("chapterPicker")
                    Button { showingChapters = true } label: { Label("章の管理", systemImage: "list.bullet") }.labelStyle(.iconOnly).accessibilityIdentifier("chapterManager")
                    Button { let chapter = Chapter(); novel.chapters.append(chapter); chapterID = chapter.id } label: { Label("章を追加", systemImage: "plus") }.labelStyle(.iconOnly)
                }
                }
            }.padding(.horizontal, 16).padding(.vertical, 6)
            Divider()
            if activeTab != "執筆" {
                PositionEditor(text: noteContent, chapterID: novel.id, jump: notesJump, fontSize: editorFontSize, tracksPosition: false, accessibilityID: "notesEditor", accessibilityName: activeTab) { _ in }
                    .id(activeTab)
                HStack {
                    Text(L10n.format("%@ · %d文字", L10n.text(activeTab), noteContent.wrappedValue.count))
                    Spacer()
                    Text(status)
                    Button("保存", action: flush)
                }.font(.caption).foregroundStyle(.secondary).padding(12)
            } else if let index {
                ClearTitleField(label: "章の名前", text: $novel.chapters[index].title, identifier: "chapterTitle")
                    .font(.subheadline).padding(.horizontal, 16).padding(.vertical, 6)
                PositionEditor(text: $novel.chapters[index].text, chapterID: novel.chapters[index].id, jump: jump, fontSize: editorFontSize) { position = $0 }
                    .id(novel.chapters[index].id)
                Divider()
                HStack {
                    Text("\(novel.chapters[index].text.count)文字")
                    Spacer()
                    Text(status)
                    Button("保存", action: flush).keyboardShortcut("s")
                }.font(.caption).foregroundStyle(.secondary).padding(12)
            } else {
                ContentUnavailableView("章を追加して書きはじめる", systemImage: "doc.badge.plus", description: Text("上の＋から章を作成できます"))
            }
        }
        .navigationTitle("")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarLeading) { tabs }
            #else
            ToolbarItem(placement: .navigation) { tabs }
            #endif
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Section("本文の文字サイズ · \(Int(editorFontSize))") {
                        Button("文字を大きく", systemImage: "textformat.size.larger") { editorFontSize = min(32, editorFontSize + 2) }.disabled(editorFontSize >= 32).accessibilityIdentifier("fontIncrease")
                        Button("文字を小さく", systemImage: "textformat.size.smaller") { editorFontSize = max(12, editorFontSize - 2) }.disabled(editorFontSize <= 12).accessibilityIdentifier("fontDecrease")
                        Button("標準サイズに戻す") { editorFontSize = 16 }
                    }
                    Button("章の並べ替え・削除", systemImage: "list.bullet") { showingChapters = true }
                    Button("作品横断検索", systemImage: "magnifyingglass", action: openSearch)
                    Divider()
                    Button("ここにしおりを挟む", systemImage: "bookmark") { addBookmark() }.disabled(index == nil)
                    Button("しおり一覧", systemImage: "list.bullet") { showingBookmarks = true }
                    Button("作品を複製", systemImage: "doc.on.doc", action: duplicate)
                    Button("TXT書き出し", systemImage: "square.and.arrow.up") { flush(); exporting = true }
                } label: { Label("作品メニュー", systemImage: "ellipsis.circle") }.accessibilityIdentifier("novelMenu")
            }
            ToolbarItem(placement: .primaryAction) {
                Button { showingInfo = true } label: { Label("Info・使い方", systemImage: "info.circle") }.accessibilityIdentifier("infoButton")
            }
        }
        .sheet(isPresented: $showingChapters) {
            ChapterManager(novel: $novel, selected: $chapterID, persist: { changed(); flush() })
        }
        .sheet(isPresented: $showingInfo) { InfoView() }
        .sheet(isPresented: $showingBookmarks) {
            NavigationStack {
                List {
                    ForEach(novel.bookmarks ?? []) { mark in
                        Button {
                            chapterID = mark.chapterID
                            position = mark.offset
                            ReadingPosition.save(mark.offset, chapter: mark.chapterID)
                            jump = EditorJump(offset: mark.offset)
                            showingBookmarks = false
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(mark.label)
                                Text(novel.chapters.first(where: { $0.id == mark.chapterID })?.title ?? L10n.text("章が見つかりません")).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("bookmarkRow")
                        .disabled(!novel.chapters.contains(where: { $0.id == mark.chapterID }))
                        .contextMenu {
                            Button("しおりを削除", role: .destructive) { novel.bookmarks?.removeAll { $0.id == mark.id } }
                        }
                    }
                    .onDelete { offsets in novel.bookmarks?.remove(atOffsets: offsets) }
                }
                .overlay { if (novel.bookmarks ?? []).isEmpty { ContentUnavailableView("しおりはまだありません", systemImage: "bookmark", description: Text("作品メニューから現在の位置にしおりを挟めます")) } }
                .navigationTitle("しおり")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("閉じる") { showingBookmarks = false } }
                    #if os(iOS)
                    ToolbarItem(placement: .primaryAction) { EditButton() }
                    #endif
                }
            }.frame(minWidth: 300, minHeight: 300)
        }
        .fileExporter(isPresented: $exporting, document: PlainTextDocument(text: novel.plainText), contentType: .plainText, defaultFilename: novel.title.isEmpty ? L10n.text("無題の作品") : novel.title) { result in
            if case .failure(let error) = result { exportError = error.localizedDescription }
        }
        .alert("書き出しできませんでした", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) { Button("閉じる", role: .cancel) {} } message: { Text(exportError ?? "") }
        .onAppear {
            let saved = UserDefaults.standard.string(forKey: chapterKey).flatMap(UUID.init(uuidString:))
            chapterID = novel.chapters.first(where: { $0.id == saved })?.id ?? novel.chapters.first?.id
            restorePosition()
            applySearchTarget()
        }
        .onChange(of: searchTarget) { applySearchTarget() }
        .onChange(of: novel) { changed() }
        .onChange(of: chapterID) {
            if let chapterID { UserDefaults.standard.set(chapterID.uuidString, forKey: chapterKey) }
            restorePosition()
            if let hit = pendingChapterSearch, hit.chapterID == chapterID {
                jump = EditorJump(offset: hit.offset, length: hit.length)
                pendingChapterSearch = nil
            }
            flush()
        }
    }
    private var tabs: some View {
        HStack(spacing: 6) {
            ForEach(["執筆", "プロット", "アイデア", "メモ"], id: \.self) { tab in
                Button {
                    flush()
                    notesJump = EditorJump(offset: 0)
                    activeTab = tab
                } label: {
                    Text(LocalizedStringKey(tab)).font(.system(size: 13, weight: activeTab == tab ? .bold : .regular))
                        .foregroundStyle(activeTab == tab ? Color.accentColor : Color.secondary)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab-" + tab)
                .accessibilityAddTraits(activeTab == tab ? .isSelected : [])
            }
        }.fixedSize(horizontal: true, vertical: false)
    }
    private var noteContent: Binding<String> {
        Binding(get: {
            switch activeTab {
            case "プロット": return novel.writingNotes?.plot ?? ""
            case "アイデア": return novel.writingNotes?.ideas ?? ""
            default: return novel.writingNotes?.memo ?? ""
            }
        }, set: { value in
            if novel.writingNotes == nil { novel.writingNotes = WritingNotes() }
            switch activeTab {
            case "プロット": novel.writingNotes?.plot = value
            case "アイデア": novel.writingNotes?.ideas = value
            default: novel.writingNotes?.memo = value
            }
        })
    }
    private func applySearchTarget() {
        guard let hit = searchTarget, hit.novelID == novel.id else { return }
        if ["プロット", "アイデア", "メモ"].contains(hit.field) {
            activeTab = hit.field
            notesJump = EditorJump(offset: hit.offset, length: hit.length)
        } else {
            activeTab = "執筆"
            if let id = hit.chapterID {
                ReadingPosition.save(hit.field == "執筆" ? hit.offset : 0, chapter: id)
                if chapterID != id && hit.field == "執筆" { pendingChapterSearch = hit }
                chapterID = id
            }
            jump = EditorJump(offset: hit.field == "執筆" ? hit.offset : 0, length: hit.field == "執筆" ? hit.length : 0)
        }
    }
    private func restorePosition() {
        guard let chapterID else { return }
        position = ReadingPosition.load(chapterID)
        jump = EditorJump(offset: position)
    }
    private func addBookmark() {
        guard let index else { return }
        let chapter = novel.chapters[index]
        let text = chapter.text as NSString
        let offset = min(max(0, position), text.length)
        let range = text.rangeOfComposedCharacterSequences(for: NSRange(location: offset, length: min(32, text.length - offset)))
        let excerpt = text.substring(with: range).replacingOccurrences(of: "\n", with: " ")
        let mark = Bookmark(chapterID: chapter.id, offset: offset, label: excerpt.isEmpty ? L10n.format("%@ のしおり", chapter.title) : excerpt)
        if novel.bookmarks == nil { novel.bookmarks = [] }
        novel.bookmarks?.append(mark)
    }
}

/// Clear the visible field on focus; a tap without replacement leaves the stored title intact.
struct ClearTitleField: View {
    let label: String
    @Binding var text: String
    let identifier: String
    @State private var draft = ""
    @FocusState private var editing: Bool
    var body: some View {
        TextField(LocalizedStringKey(label), text: $draft)
            .textFieldStyle(.plain)
            .focused($editing)
            .accessibilityIdentifier(identifier)
            .onAppear { draft = text }
            .onChange(of: editing) { _, active in draft = active ? "" : text }
            .onChange(of: draft) { if editing && !draft.isEmpty { text = draft } }
            .onChange(of: text) { if !editing { draft = text } }
            .onSubmit { editing = false }
    }
}

struct ChapterManager: View {
    @Binding var novel: Novel
    @Binding var selected: UUID?
    let persist: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var deletion: Chapter?
    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(novel.chapters.enumerated()), id: \.element.id) { index, chapter in
                    HStack {
                        Button {
                            selected = chapter.id
                            dismiss()
                        } label: {
                            HStack {
                                Text("\(index + 1). \(chapter.title.isEmpty ? L10n.text("無題の章") : chapter.title)")
                                if selected == chapter.id { Image(systemName: "checkmark") }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(.plain)
                        Button { novel.moveChapter(chapter.id, by: -1); persist() } label: { Image(systemName: "arrow.up") }
                            .disabled(index == 0).accessibilityLabel("\(chapter.title)を上へ").accessibilityIdentifier("chapterUp")
                        Button { novel.moveChapter(chapter.id, by: 1); persist() } label: { Image(systemName: "arrow.down") }
                            .disabled(index == novel.chapters.count - 1).accessibilityLabel("\(chapter.title)を下へ").accessibilityIdentifier("chapterDown")
                        Button(role: .destructive) { deletion = chapter } label: { Image(systemName: "trash") }
                            .accessibilityLabel("\(chapter.title)を削除").accessibilityIdentifier("chapterDelete")
                    }.buttonStyle(.borderless)
                }
                .onMove { source, destination in novel.chapters.move(fromOffsets: source, toOffset: destination); persist() }
            }
            .overlay { if novel.chapters.isEmpty { ContentUnavailableView("章はありません", systemImage: "doc") } }
            .navigationTitle("章の管理")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } }
                #if os(iOS)
                ToolbarItem(placement: .primaryAction) { EditButton() }
                #endif
            }
            .alert("章を削除しますか？", isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }), presenting: deletion) { chapter in
                Button("削除", role: .destructive) {
                    novel.deleteChapter(chapter.id)
                    ReadingPosition.save(0, chapter: chapter.id)
                    if selected == chapter.id { selected = novel.chapters.first?.id }
                    deletion = nil
                    persist()
                }
                Button("キャンセル", role: .cancel) { deletion = nil }
            } message: { chapter in Text("「\(chapter.title)」の本文と、この章のしおりを削除します。この操作は取り消せません。") }
        }.frame(minWidth: 320, minHeight: 320)
    }
}
