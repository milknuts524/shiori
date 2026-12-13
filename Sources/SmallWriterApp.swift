import SwiftUI
import UniformTypeIdentifiers

@main struct SmallWriterApp: App {
    @State private var store = LibraryStore()
    init() { EditorPreferences.migrateStandardSize() }
    var body: some Scene {
        WindowGroup { LibraryView(store: store) }
        #if os(macOS)
        .defaultSize(width: 1100, height: 760)
        .commands { CommandGroup(replacing: .newItem) { Button("新しい作品") { _ = store.create() }.keyboardShortcut("n").disabled(!store.ready) } }
        #endif
    }
}

struct LibraryView: View {
    @Bindable var store: LibraryStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var editorWindow = UUID()
    @State private var selected: UUID?
    @State private var chapterID: UUID?
    #if os(macOS)
    @State private var collapsedWork: UUID?
    @State private var chapterDeletion: SidebarChapterDeletion?
    #endif
    #if os(iOS)
    @State private var showsRefreshStatus = false
    private func refreshCloudSync() async {
        guard store.ready, !store.restoring, !store.replacing, !store.syncApplying else { return }
        guard store.syncEnabled else { showingCloudSync = true; return }
        showsRefreshStatus = true
        guard !store.syncRunning else { return }
        store.flush()
        await store.synchronize()
    }
    #endif
    @State private var showingCloudSync = false
    @State private var showingInfo = false
    @State private var showingSearch = false
    @State private var searchTarget: SearchHit?
    @State private var deletion: Novel?
    @State private var exportingBackup = false
    @State private var importingBackup = false
    @State private var backupDocument = BackupDocument(novels: [])
    @State private var backupMessage: String?
    @AppStorage("lastNovel") private var lastNovel = ""
    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                ForEach(store.novels) { novel in
                    Group {
                        #if os(macOS)
                        Button {
                            if selected == novel.id {
                                collapsedWork = collapsedWork == novel.id ? nil : novel.id
                            } else {
                                collapsedWork = nil
                                selected = novel.id
                            }
                        } label: {
                            HStack {
                                Image(systemName: selected == novel.id && collapsedWork != novel.id ? "chevron.down" : "chevron.right")
                                    .font(.caption)
                                    .accessibilityHidden(true)
                                workTitle(novel)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .accessibilityValue(Text(selected == novel.id && collapsedWork != novel.id ? "展開中" : "折りたたみ中"))
                        #else
                        NavigationLink(value: novel.id) { workTitle(novel) }
                        #endif
                    }
                    .tag(novel.id)
                    .accessibilityIdentifier("work-" + novel.id.uuidString)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("削除") { deletion = novel }.tint(.red).disabled(store.deleting.contains(novel.id))
                    }
                    .contextMenu {
                        Button("作品を複製", systemImage: "doc.on.doc") { selected = store.duplicate(novel.id) }
                        Button("作品を削除", systemImage: "trash", role: .destructive) { deletion = novel }.disabled(store.deleting.contains(novel.id))
                    }
                    #if os(macOS)
                    if selected == novel.id, collapsedWork != novel.id {
                        sidebarChapters(novel)
                    }
                    #endif
                }
            }
            #if os(macOS)
            .navigationSplitViewColumnWidth(min: 210, ideal: 245, max: 400)
            #endif
            #if os(iOS)
            .refreshable { await refreshCloudSync() }
            #endif
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 6) {
                HStack {
                    Spacer()
                    Button { selected = store.create() } label: {
                        Label("新しい作品", systemImage: "plus")
                            .labelStyle(.titleAndIcon)
                    }
                    .buttonStyle(.borderless)
                    .disabled(!store.ready)
                    .accessibilityIdentifier("createWork")
                }
                #if os(iOS)
                if showsRefreshStatus {
                    HStack(spacing: 6) {
                        if store.syncRunning { ProgressView().controlSize(.small) }
                        Text(store.syncStatus).font(.caption).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("pullSyncStatus")
                    }
                }
                #endif
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.bar)
                .overlay(alignment: .bottom) { Divider() }
            }
            .navigationTitle("Small Writer")
            .overlay { if store.novels.isEmpty { ContentUnavailableView("物語を書きはじめる", systemImage: "book.closed", description: Text("＋から新しい作品を作成できます")).allowsHitTesting(false) } }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("全作品のバックアップを保存", systemImage: "square.and.arrow.up") {
                            store.flush()
                            backupDocument = BackupDocument(novels: store.novels.filter { !store.deleting.contains($0.id) })
                            exportingBackup = true
                        }.accessibilityIdentifier("backupExport")
                        Button("バックアップから復元", systemImage: "square.and.arrow.down") { importingBackup = true }
                            .accessibilityIdentifier("backupImport")
                    } label: { Label("バックアップ", systemImage: "externaldrive") }
                    .disabled(!store.ready || store.restoring)
                    .accessibilityIdentifier("backupMenu")
                }
                ToolbarItem(placement: .primaryAction) { Button { showingCloudSync = true } label: { Label(store.syncIndicatorLabel, systemImage: store.syncSymbol) }.help(store.syncIndicatorLabel + "\n" + store.syncStatus).accessibilityLabel(store.syncIndicatorLabel).accessibilityIdentifier("cloudSync") }
                ToolbarItem(placement: .primaryAction) { Button { showingSearch = true } label: { Label("作品横断検索", systemImage: "magnifyingglass") }.accessibilityIdentifier("librarySearch") }
                ToolbarItem(placement: .primaryAction) { Button { showingInfo = true } label: { Label("Info・使い方", systemImage: "info.circle") }.accessibilityIdentifier("infoButton") }
            }
        } detail: {
            if let selected, let index = store.novels.firstIndex(where: { $0.id == selected }) {
                NovelView(novel: $store.novels[index], chapterID: $chapterID, status: store.status, changed: { store.changed(selected) }, flush: { store.flush() }, duplicate: { self.selected = store.duplicate(selected) }, searchTarget: searchTarget, openSearch: { showingSearch = true }, syncSymbol: store.syncSymbol, syncLabel: store.syncIndicatorLabel, compositionChanged: { store.setComposing($0, window: editorWindow) }, openSync: { showingCloudSync = true }, editorFocusChanged: { store.setEditorFocused($0, $1) }).disabled(store.deleting.contains(selected)).id(selected)
            } else { ContentUnavailableView("あなたの物語に、続きを。", systemImage: "pencil.line", description: Text("作品を選択するか、新しく作成してください")) }
        }
        #if os(iOS)
        .navigationSplitViewStyle(.prominentDetail)
        #endif
        .disabled(store.replacing || store.syncApplying)
        .overlay { if store.restoring { ProgressView("バックアップを復元中…").padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16)) } }
        .fileExporter(isPresented: $exportingBackup, document: backupDocument, contentType: .json, defaultFilename: "Small Writer Backup") { result in
            if case .failure(let error) = result { backupMessage = error.localizedDescription }
        }
        .fileImporter(isPresented: $importingBackup, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                Task {
                    do {
                        let restored = try await store.restore(from: url)
                        if let first = restored.first { selected = first.id }
                        backupMessage = L10n.format("%d作品を復元しました。既存の作品は変更していません。", restored.count)
                    } catch { backupMessage = error.localizedDescription }
                }
            case .failure(let error): backupMessage = error.localizedDescription
            }
        }
        .alert("バックアップ", isPresented: Binding(get: { backupMessage != nil }, set: { if !$0 { backupMessage = nil } })) {
            Button("閉じる", role: .cancel) { backupMessage = nil }
        } message: { Text(backupMessage ?? "") }
        .onChange(of: store.novels.map(\.id)) {
            if let selected, !store.novels.contains(where: { $0.id == selected }) { self.selected = nil; searchTarget = nil }
        }
        .alert("作品を削除しますか？", isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }), presenting: deletion) { novel in
            Button("削除", role: .destructive) { store.delete(novel.id); deletion = nil }
            Button("キャンセル", role: .cancel) { deletion = nil }
        } message: { novel in
            Text(L10n.format("「%@」の章・本文・資料・しおりを削除します。この操作は取り消せません。", novel.title))
        }
        #if os(macOS)
        .alert("章を削除しますか？", isPresented: Binding(get: { chapterDeletion != nil }, set: { if !$0 { chapterDeletion = nil } }), presenting: chapterDeletion) { request in
            Button("削除", role: .destructive) { deleteSidebarChapter(request) }
            Button("キャンセル", role: .cancel) {}
        } message: { request in
            Text("「\(request.chapter.title)」の本文と、この章のしおりを削除します。この操作は取り消せません。")
        }
        #endif
        .sheet(isPresented: $showingSearch) {
            LibrarySearchView(store: store, workID: selected) { hit in
                searchTarget = hit
                selected = hit.novelID
                showingSearch = false
            }
        }
        .sheet(isPresented: $showingCloudSync) { CloudSyncView(store: store) }
        .sheet(isPresented: $showingInfo) { InfoView() }
        .onAppear { if let id = UUID(uuidString: lastNovel), store.novels.contains(where: { $0.id == id }) { selected = id } }
        .onChange(of: selected) { _, id in
            if let id { lastNovel = id.uuidString }
            if searchTarget?.novelID != id { searchTarget = nil }
            store.flush()
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { store.flush(); return }
            while !Task.isCancelled {
                await store.synchronize()
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { store.flush() } }
        .alert("保存について", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("再試行") { store.flush() }
            Button("閉じる", role: .cancel) {}
        } message: { Text(store.errorMessage ?? "") }
    }

    private func workTitle(_ novel: Novel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(novel.title.isEmpty ? L10n.text("無題の作品") : novel.title).font(.headline)
            Text("\(novel.chapters.count)章").font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical, 5)
    }

    #if os(macOS)
    private struct SidebarChapterDeletion {
        let workID: UUID
        let chapter: Chapter
    }

    private func sidebarChapters(_ novel: Novel) -> some View {
        ForEach(Array(novel.chapters.enumerated()), id: \.element.id) { offset, chapter in
            HStack(spacing: 6) {
                Button {
                    chapterID = chapter.id
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .opacity(chapterID == chapter.id ? 1 : 0)
                            .accessibilityHidden(true)
                        Text(chapter.title.isEmpty ? L10n.text("無題の章") : chapter.title)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(chapterID == chapter.id ? .isSelected : [])
                .accessibilityIdentifier("sidebarChapter-" + chapter.id.uuidString)
                Button { moveSidebarChapter(chapter.id, in: novel.id, by: -1) } label: {
                    Image(systemName: "arrow.up")
                }.disabled(offset == 0).accessibilityLabel("章を上へ移動")
                Button { moveSidebarChapter(chapter.id, in: novel.id, by: 1) } label: {
                    Image(systemName: "arrow.down")
                }.disabled(offset == novel.chapters.count - 1).accessibilityLabel("章を下へ移動")
            }
            .buttonStyle(.borderless)
            .font(.subheadline)
            .padding(.leading, 12)
            .selectionDisabled()
            .contextMenu {
                Button("次の章を追加", systemImage: "plus") {
                    guard let index = store.novels.firstIndex(where: { $0.id == novel.id }),
                          let newChapter = store.novels[index].addChapter(after: chapter.id) else { return }
                    chapterID = newChapter
                    store.changed(novel.id)
                    store.flush()
                }
                Button("削除", systemImage: "trash", role: .destructive) {
                    chapterDeletion = SidebarChapterDeletion(workID: novel.id, chapter: chapter)
                }
            }
            .disabled(store.deleting.contains(novel.id))
        }
    }

    private func deleteSidebarChapter(_ request: SidebarChapterDeletion) {
        guard !store.deleting.contains(request.workID),
              let index = store.novels.firstIndex(where: { $0.id == request.workID }),
              store.novels[index].chapters.contains(where: { $0.id == request.chapter.id }) else { return }
        let id = request.chapter.id
        store.novels[index].deleteChapter(id)
        ReadingPosition.save(0, chapter: id)
        if selected == request.workID, chapterID == id {
            chapterID = store.novels[index].chapters.first?.id
        }
        store.changed(request.workID)
        store.flush()
    }

    private func moveSidebarChapter(_ chapter: UUID, in work: UUID, by distance: Int) {
        guard let index = store.novels.firstIndex(where: { $0.id == work }) else { return }
        store.novels[index].moveChapter(chapter, by: distance)
        store.changed(work)
        store.flush()
    }
    #endif
}

struct LibrarySearchView: View {
    @Bindable var store: LibraryStore
    let workID: UUID?
    var novels: [Novel] { store.novels }
    let select: (SearchHit) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var hits: [SearchHit] = []
    @State private var searching = false
    @State private var replacementMode = false
    @State private var replacement = ""
    @State private var scope: ReplacementScope = .work
    @State private var includeNotes = false
    @State private var confirmation: ReplacementPlan?
    @State private var message: String?
    private var chapterID: UUID? {
        guard let workID else { return nil }
        let saved = UserDefaults.standard.string(forKey: "lastChapter." + workID.uuidString).flatMap(UUID.init(uuidString:))
        return saved ?? novels.first(where: { $0.id == workID })?.chapters.first?.id
    }
    private func plan(only hit: SearchHit? = nil) -> ReplacementPlan {
        LibraryReplacement.plan(in: novels, query: query, replacement: replacement, scope: scope,
                                workID: workID, chapterID: chapterID, includeNotes: includeNotes, only: hit)
    }
    private var visibleHits: [SearchHit] {
        guard replacementMode else { return hits }
        return hits.filter { hit in
            (scope == .library || hit.novelID == workID) &&
            (hit.field == "執筆" ? (scope != .chapter || hit.chapterID == chapterID) :
                (includeNotes && scope != .chapter && ["プロット", "アイデア", "メモ"].contains(hit.field)))
        }
    }
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("操作", selection: $replacementMode) { Text("検索").tag(false); Text("置換").tag(true) }.pickerStyle(.segmented).padding(.horizontal).fixedSize(horizontal: false, vertical: true)
                if replacementMode {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("置換後の文字（空欄で削除）", text: $replacement).textFieldStyle(.roundedBorder).accessibilityIdentifier("replacementText")
                        Picker("対象", selection: $scope) {
                            ForEach(ReplacementScope.allCases) { item in Text(LocalizedStringKey(item.rawValue)).tag(item) }
                        }
                        Toggle("資料も含める", isOn: $includeNotes).disabled(scope == .chapter)
                        Text("本文が対象です。作品名・章名は変更しません。大文字と小文字は区別しません。")
                            .font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Button("すべて置換") { confirmation = plan() }.disabled(query.isEmpty || !store.ready || (scope != .library && workID == nil))
                                .accessibilityIdentifier("replaceAll")
                            Button("直前の置換を取り消す") { Task { do { try await store.undoReplacement() } catch { message = error.localizedDescription } } }
                                .disabled(!store.canUndoReplacement)
                        }
                    }.padding()
                }
            List(visibleHits) { hit in
                Button { select(hit) } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(hit.workTitle).font(.headline)
                        Text(hit.location).font(.caption).foregroundStyle(.secondary)
                        Text(hit.excerpt).font(.subheadline).lineLimit(3)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(.borderless).accessibilityIdentifier("searchResult")
                if replacementMode {
                    Button("この箇所を置換") { confirmation = plan(only: hit) }.buttonStyle(.borderless).accessibilityIdentifier("replaceOne")
                }
            }
            .overlay {
                if searching { ProgressView() }
                else if query.isEmpty { ContentUnavailableView("すべての作品を検索", systemImage: "magnifyingglass", description: Text("作品名・章名・本文・プロット・アイデア・メモが対象です")) }
                else if visibleHits.isEmpty { ContentUnavailableView.search(text: query) }
            }
            }
            .disabled(store.replacing)
            .interactiveDismissDisabled(store.replacing)
            .alert("置換を確認", isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } })) {
                Button("置換する", role: .destructive) {
                    if let pending = confirmation {
                        Task { do { try await store.applyReplacement(pending) } catch { message = error.localizedDescription } }
                    }
                    confirmation = nil
                }.disabled(confirmation?.count == 0)
                Button("キャンセル", role: .cancel) { confirmation = nil }
            } message: { Text(L10n.format("%d作品・%d箇所を置換して保存します。", confirmation?.after.count ?? 0, confirmation?.count ?? 0)) }
            .alert("置換", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("閉じる", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .searchable(text: $query, placement: .automatic, prompt: "作品・本文・資料を検索")
            .navigationTitle("作品横断検索")
            .safeAreaInset(edge: .bottom) {
                if !query.isEmpty && !searching {
                    Text(visibleHits.count == 200 ? L10n.text("先頭200件を表示しています。検索語を絞ってください。") : L10n.format("%d件", visibleHits.count))
                        .font(.caption).foregroundStyle(.secondary).padding(8)
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
            .task(id: SearchRequest(query: query, novels: novels, scope: scope, notes: includeNotes, replacing: replacementMode)) {
                let term = query
                guard !term.isEmpty else { hits = []; searching = false; return }
                searching = true
                do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                let snapshot = novels
                let filtered = replacementMode ? snapshot.filter { scope == .library || $0.id == workID } : snapshot
                let isReplacing = replacementMode, selectedScope = scope, selectedChapter = chapterID, notes = includeNotes
                let found = await Task.detached(priority: .userInitiated) {
                    var source = filtered
                    if isReplacing {
                        for index in source.indices {
                            source[index].title = ""
                            source[index].chapters = source[index].chapters.filter { selectedScope != .chapter || $0.id == selectedChapter }.map { chapter in var copy = chapter; copy.title = ""; return copy }
                            if !notes || selectedScope == .chapter { source[index].writingNotes = nil }
                        }
                    }
                    var hits = LibrarySearch.find(in: source, query: term)
                    for index in hits.indices {
                        let original = snapshot.first(where: { $0.id == hits[index].novelID })
                        hits[index].workTitle = original?.title ?? ""
                        if let chapter = original?.chapters.first(where: { $0.id == hits[index].chapterID }), hits[index].field == "執筆" { hits[index].location = chapter.title }
                    }
                    return hits
                }.value
                guard !Task.isCancelled else { return }
                hits = found
                searching = false
            }
        }
        #if os(macOS)
        .frame(minWidth: 320, minHeight: 400)
        #endif
        .onAppear { if workID == nil { scope = .library } }
    }
}

private struct SearchRequest: Equatable {
    var query: String
    var novels: [Novel]
    var scope: ReplacementScope
    var notes: Bool
    var replacing: Bool
}
