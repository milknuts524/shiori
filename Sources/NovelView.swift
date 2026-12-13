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

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var archive: BackupArchive
    init(novels: [Novel]) { archive = BackupArchive(novels: novels) }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw BackupError.invalid }
        archive = try BackupArchive.decode(data)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try archive.encoded())
    }
}

struct NovelView: View {
    @Binding var novel: Novel
    @Binding var chapterID: UUID?
    let status: String
    let changed: () -> Void
    let flush: () -> Void
    let duplicate: () -> Void
    let searchTarget: SearchHit?
    let openSearch: () -> Void
    var syncSymbol = "icloud.slash"
    var syncLabel = L10n.text("iCloud同期：オフ")
    var compositionChanged: (Bool) -> Void = { _ in }
    var openSync: () -> Void = {}
    var editorFocusChanged: (UUID, Bool) -> Void = { _, _ in }
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var roomyEditor = false
    @AppStorage("dualReferenceVisible") private var dualReferenceVisible = true
    private var usesDualReferences: Bool { roomyEditor && dualReferenceVisible }
    #endif
    @State private var manuscriptFocusRequest: UUID?
    @State private var jump = EditorJump(offset: 0)
    @State private var position = 0
    @State private var showingBookmarks = false
    @State private var showingInfo = false
    @State private var showingChapters = false
    @State private var activeTab = "執筆"
    #if os(macOS)
    @AppStorage("macDarkWriting") private var macDarkWriting = true
    @AppStorage("macReferencePanel") private var showsReferencePanel = true
    @State private var referenceTab = "プロット"
    #endif
    private var writingSection: Bool {
        #if os(macOS)
        true
        #else
        usesDualReferences || activeTab == "執筆"
        #endif
    }
    private var blackCanvas: Bool {
        #if os(macOS)
        macDarkWriting
        #else
        false
        #endif
    }
    private var selectedNote: String {
        #if os(macOS)
        referenceTab
        #else
        activeTab
        #endif
    }
    @State private var pendingChapterSearch: SearchHit?
    @State private var notesJump = EditorJump(offset: 0)
    @AppStorage("editorFontSize") private var editorFontSize = 16.0
    @State private var exporting = false
    @State private var exportDocument = PlainTextDocument(text: "")
    @State private var exportFilename = ""
    @State private var exportError: String?
    private var index: Int? { novel.chapters.firstIndex { $0.id == chapterID } }
    private var chapterKey: String { "lastChapter.\(novel.id.uuidString)" }
    var body: some View {
        workspace
        #if os(macOS)
        .preferredColorScheme(macDarkWriting ? .dark : nil)
        #endif
        .navigationTitle("")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarLeading) {
                if usesDualReferences {
                    Text("執筆").font(.subheadline)
                } else if #available(iOS 27, *) {
                    sectionMenu
                } else if horizontalSizeClass == .compact { sectionMenu } else { tabs }
            }
            ToolbarItem(placement: .primaryAction) {
                if roomyEditor {
                    Button { flush(); dualReferenceVisible.toggle() } label: { Label("資料パネル", systemImage: "sidebar.right") }
                        .accessibilityIdentifier("toggleDualReference")
                }
            }
            #else
            ToolbarItem(placement: .navigation) { Text("執筆").font(.subheadline) }
            ToolbarItem(placement: .primaryAction) {
                Button { showsReferencePanel.toggle() } label: { Label("資料パネル", systemImage: "sidebar.right") }
                    .accessibilityIdentifier("toggleReferencePanel")
            }
            #endif
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    #if os(macOS)
                    Toggle("黒い背景で執筆", isOn: $macDarkWriting)
                    Divider()
                    #endif
                    Section("本文の文字サイズ · \(Int(editorFontSize))") {
                        Button("文字を大きく", systemImage: "textformat.size.larger") { editorFontSize = min(32, editorFontSize + 2) }.disabled(editorFontSize >= 32).accessibilityIdentifier("fontIncrease")
                        Button("文字を小さく", systemImage: "textformat.size.smaller") { editorFontSize = max(12, editorFontSize - 2) }.disabled(editorFontSize <= 12).accessibilityIdentifier("fontDecrease")
                        Button("標準サイズに戻す") { editorFontSize = 16 }
                    }
                    Button("章の並べ替え・削除", systemImage: "list.bullet") { showingChapters = true }
                    Button("作品横断検索", systemImage: "magnifyingglass", action: openSearch)
                    Button(syncLabel, systemImage: syncSymbol, action: openSync).accessibilityIdentifier("workCloudSync")
                    Divider()
                    Button("ここにしおりを挟む", systemImage: "bookmark") { addBookmark() }.disabled(index == nil)
                    Button("しおり一覧", systemImage: "list.bullet") { showingBookmarks = true }
                    Button("作品を複製", systemImage: "doc.on.doc", action: duplicate)
                    Menu {
                        ForEach(TextExportScope.allCases) { scope in
                            Button(LocalizedStringKey(scope.rawValue)) {
                                flush()
                                exportDocument = PlainTextDocument(text: novel.textExport(scope))
                                let title = novel.title.isEmpty ? L10n.text("無題の作品") : novel.title
                                exportFilename = title + " - " + L10n.text(scope.rawValue)
                                exporting = true
                            }.accessibilityIdentifier("export-" + scope.id)
                        }
                    } label: { Label("TXT書き出し", systemImage: "square.and.arrow.up") }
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
            }
        #if os(macOS)
        .frame(minWidth: 300, minHeight: 300)
        #endif
        }
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .plainText, defaultFilename: exportFilename) { result in
            if case .failure(let error) = result { exportError = error.localizedDescription }
        }
        .alert("書き出しできませんでした", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) { Button("閉じる", role: .cancel) {} } message: { Text(exportError ?? "") }
        .onAppear {
            let saved = UserDefaults.standard.string(forKey: chapterKey).flatMap(UUID.init(uuidString:))
            chapterID = novel.chapters.first(where: { $0.id == saved })?.id ?? novel.chapters.first?.id
            restorePosition()
            applySearchTarget()
        }
        .onDisappear { compositionChanged(false) }
        .onChange(of: writingSection) { if !writingSection { manuscriptFocusRequest = nil } }
        .onChange(of: searchTarget) { applySearchTarget() }
        .onChange(of: novel) { changed() }
        .onChange(of: novel.chapters.map(\.id)) {
            if index == nil { chapterID = novel.chapters.first?.id }
        }
        .onChange(of: chapterID) {
            manuscriptFocusRequest = nil
            if let chapterID, index != nil { UserDefaults.standard.set(chapterID.uuidString, forKey: chapterKey) }
            restorePosition()
            if let hit = pendingChapterSearch, hit.chapterID == chapterID {
                jump = EditorJump(offset: hit.offset, length: hit.length)
                pendingChapterSearch = nil
            }
            flush()
        }
    }
    @ViewBuilder private var workspace: some View {
        #if os(macOS)
        HSplitView {
            manuscript.frame(minWidth: 320)
            if showsReferencePanel { referencePanel.frame(minWidth: 240, idealWidth: 300, maxWidth: 480) }
        }
        #else
        GeometryReader { geometry in
            let roomy = geometry.size.width >= 580 && verticalSizeClass != .compact
            // Keep the manuscript at the same structural position while folding.
            HStack(spacing: 0) {
                manuscript.frame(maxWidth: .infinity)
                if roomy && dualReferenceVisible {
                    Divider()
                    DualReferencePanel(novel: $novel, fontSize: editorFontSize, flush: flush,
                                       compositionChanged: compositionChanged, editorFocusChanged: editorFocusChanged, searchTarget: searchTarget)
                        .frame(width: max(230, min(360, geometry.size.width * 0.38)))
                }
            }
            .onAppear { roomyEditor = roomy; if roomy && dualReferenceVisible { activeTab = "執筆" } }
            .onChange(of: roomy) { flush(); roomyEditor = roomy; if roomy && dualReferenceVisible { activeTab = "執筆" } }
        }
        #endif
    }
    // An outgoing editor can still receive a delegate callback after a chapter is moved or removed.
    private func chapterBinding(_ chapter: Chapter) -> Binding<Chapter> {
        Binding(
            get: { novel.chapters.first(where: { $0.id == chapter.id }) ?? chapter },
            set: { updated in
                guard let index = novel.chapters.firstIndex(where: { $0.id == chapter.id }) else { return }
                novel.chapters[index] = updated
            }
        )
    }

    private func moveChapter(_ direction: Int) {
        guard let index, novel.chapters.indices.contains(index + direction) else { return }
        manuscriptFocusRequest = nil
        chapterID = novel.chapters[index + direction].id
    }
    private var manuscript: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                ClearTitleField(label: "作品名", text: $novel.title, identifier: "novelTitle").font(.headline)
                if writingSection {
                HStack {
                    Picker("章", selection: $chapterID) {
                        ForEach(novel.chapters) { chapter in Text(chapter.title.isEmpty ? L10n.text("無題の章") : chapter.title).tag(Optional(chapter.id)) }
                    }.accessibilityIdentifier("chapterPicker")
                    Button { showingChapters = true } label: { Label("章の管理", systemImage: "list.bullet") }.labelStyle(.iconOnly).accessibilityIdentifier("chapterManager")
                    Button { chapterID = novel.addChapter() } label: { Label("章を追加", systemImage: "plus") }.labelStyle(.iconOnly)
                }
                }
            }.padding(.horizontal, 16).padding(.vertical, 6)
            Divider()
            if !writingSection {
                PositionEditor(text: noteContent, chapterID: novel.id, jump: notesJump, fontSize: editorFontSize, tracksPosition: false, accessibilityID: "notesEditor", accessibilityName: activeTab, compositionChanged: compositionChanged, editorFocusChanged: editorFocusChanged) { _ in }
                    .id(activeTab)
                HStack {
                    Text(L10n.format("%@ · %d文字", L10n.text(activeTab), noteContent.wrappedValue.count))
                    Spacer()
                    Text(status)
                    Button("保存", action: flush)
                }.font(.caption).foregroundStyle(.secondary).padding(12)
            } else if let index {
                let chapter = novel.chapters[index]
                let binding = chapterBinding(chapter)
                ClearTitleField(label: "章の名前", text: binding.title, identifier: "chapterTitle") {
                    manuscriptFocusRequest = UUID()
                }
                    .id(chapter.id)
                    .font(.subheadline).padding(.horizontal, 16).padding(.vertical, 6)
                PositionEditor(text: binding.text, chapterID: chapter.id, jump: jump, fontSize: editorFontSize,
                               darkBackground: blackCanvas, chapterStep: moveChapter, focusRequest: $manuscriptFocusRequest, compositionChanged: compositionChanged, editorFocusChanged: { id, focused in
                    if focused { activeTab = "執筆" }
                    editorFocusChanged(id, focused)
                }) { position = $0 }
                    .id(chapter.id)
                Divider()
                HStack {
                    Text("\(chapter.text.count)文字")
                    Spacer()
                    Text(status)
                    Button("保存", action: flush).keyboardShortcut("s")
                }.font(.caption).foregroundStyle(.secondary).padding(12)
            } else {
                ContentUnavailableView("章を追加して書きはじめる", systemImage: "doc.badge.plus", description: Text("上の＋から章を作成できます"))
            }
        }
        .background(blackCanvas ? Color.black : Color.clear)
    }
    #if os(macOS)
    private var referencePanel: some View {
        VStack(spacing: 0) {
            Picker("資料", selection: $referenceTab) {
                ForEach(["プロット", "アイデア", "メモ"], id: \.self) { tab in
                    Text(LocalizedStringKey(tab)).tag(tab)
                }
            }.pickerStyle(.segmented).labelsHidden().padding(12).accessibilityIdentifier("referenceTabs")
            Divider()
            PositionEditor(text: noteContent, chapterID: novel.id, jump: notesJump,
                           fontSize: editorFontSize, tracksPosition: false,
                           accessibilityID: "notesEditor", accessibilityName: referenceTab, compositionChanged: compositionChanged, editorFocusChanged: editorFocusChanged) { _ in }
                .id(referenceTab)
            Divider()
            Text(L10n.format("%@ · %d文字", L10n.text(referenceTab), noteContent.wrappedValue.count))
                .font(.caption).foregroundStyle(.secondary).padding(12)
        }
        .onChange(of: referenceTab) { flush() }
        .accessibilityIdentifier("referencePanel")
    }
    #endif
    private var sectionMenu: some View {
        Menu {
            ForEach(["執筆", "プロット", "アイデア", "メモ"], id: \.self) { tab in
                Button {
                    flush()
                    notesJump = EditorJump(offset: 0)
                    activeTab = tab
                } label: {
                    if activeTab == tab { Label(LocalizedStringKey(tab), systemImage: "checkmark") }
                    else { Text(LocalizedStringKey(tab)) }
                }.accessibilityIdentifier("tab-" + tab)
            }
        } label: {
            HStack(spacing: 4) {
                Text(LocalizedStringKey(activeTab)).font(.subheadline)
                Image(systemName: "chevron.down").font(.caption2)
            }
        }.accessibilityIdentifier("sectionMenu")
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
            switch selectedNote {
            case "プロット": return novel.writingNotes?.plot ?? ""
            case "アイデア": return novel.writingNotes?.ideas ?? ""
            default: return novel.writingNotes?.memo ?? ""
            }
        }, set: { value in
            if novel.writingNotes == nil { novel.writingNotes = WritingNotes() }
            switch selectedNote {
            case "プロット": novel.writingNotes?.plot = value
            case "アイデア": novel.writingNotes?.ideas = value
            default: novel.writingNotes?.memo = value
            }
        })
    }
    private func applySearchTarget() {
        guard let hit = searchTarget, hit.novelID == novel.id else { return }
        if ["プロット", "アイデア", "メモ"].contains(hit.field) {
            #if os(macOS)
            referenceTab = hit.field
            showsReferencePanel = true
            #else
            activeTab = usesDualReferences ? "執筆" : hit.field
            #endif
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
    var submitted: () -> Void = {}
    @FocusState private var editing: Bool
    var body: some View {
        TextField(LocalizedStringKey(label), text: $text)
            .textFieldStyle(.plain)
            .focused($editing)
            .accessibilityIdentifier(identifier)
            .onSubmit { editing = false; submitted() }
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
                    }
                    .buttonStyle(.borderless)
                    .contextMenu {
                        Button("次の章を追加", systemImage: "plus") {
                            guard let newChapter = novel.addChapter(after: chapter.id) else { return }
                            selected = newChapter
                            persist()
                            dismiss()
                        }
                        Button("削除", systemImage: "trash", role: .destructive) { deletion = chapter }
                    }
                    #if os(iOS)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("削除") { deletion = chapter }.tint(.red)
                    }
                    #endif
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
        }
        #if os(macOS)
        .frame(minWidth: 320, minHeight: 320)
        #endif
    }
}
