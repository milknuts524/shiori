import SwiftUI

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
    @State private var selected: UUID?
    @State private var showingInfo = false
    @State private var showingSearch = false
    @State private var searchTarget: SearchHit?
    @AppStorage("lastNovel") private var lastNovel = ""
    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                ForEach(store.novels) { novel in
                    NavigationLink(value: novel.id) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(novel.title.isEmpty ? L10n.text("無題の作品") : novel.title).font(.headline)
                            Text("\(novel.chapters.count)章").font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                    .contextMenu {
                        Button("作品を複製", systemImage: "doc.on.doc") { selected = store.duplicate(novel.id) }
                    }
                }
            }
            .navigationTitle("Small Writer")
            .overlay { if store.novels.isEmpty { ContentUnavailableView("物語を書きはじめる", systemImage: "book.closed", description: Text("＋から新しい作品を作成できます")) } }
            .toolbar {
                ToolbarItem(placement: .primaryAction) { Button { showingSearch = true } label: { Label("作品横断検索", systemImage: "magnifyingglass") }.accessibilityIdentifier("librarySearch") }
                ToolbarItem(placement: .primaryAction) { Button { selected = store.create() } label: { Label("新しい作品", systemImage: "plus") }.disabled(!store.ready) }
                ToolbarItem(placement: .primaryAction) { Button { showingInfo = true } label: { Label("Info・使い方", systemImage: "info.circle") }.accessibilityIdentifier("infoButton") }
            }
        } detail: {
            if let selected, let index = store.novels.firstIndex(where: { $0.id == selected }) {
                NovelView(novel: $store.novels[index], status: store.status, changed: { store.changed(selected) }, flush: { store.flush() }, duplicate: { self.selected = store.duplicate(selected) }, searchTarget: searchTarget, openSearch: { showingSearch = true }).id(selected)
            } else { ContentUnavailableView("あなたの物語に、続きを。", systemImage: "pencil.line", description: Text("作品を選択するか、新しく作成してください")) }
        }
        .sheet(isPresented: $showingSearch) {
            LibrarySearchView(novels: store.novels) { hit in
                searchTarget = hit
                selected = hit.novelID
                showingSearch = false
            }
        }
        .sheet(isPresented: $showingInfo) { InfoView() }
        .onAppear { if let id = UUID(uuidString: lastNovel), store.novels.contains(where: { $0.id == id }) { selected = id } }
        .onChange(of: selected) { _, id in
            if let id { lastNovel = id.uuidString }
            if searchTarget?.novelID != id { searchTarget = nil }
            store.flush()
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { store.flush() } }
        .alert("保存について", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("再試行") { store.flush() }
            Button("閉じる", role: .cancel) {}
        } message: { Text(store.errorMessage ?? "") }
    }
}

struct LibrarySearchView: View {
    let novels: [Novel]
    let select: (SearchHit) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var hits: [SearchHit] = []
    @State private var searching = false
    var body: some View {
        NavigationStack {
            List(hits) { hit in
                Button { select(hit) } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(hit.workTitle).font(.headline)
                        Text(hit.location).font(.caption).foregroundStyle(.secondary)
                        Text(hit.excerpt).font(.subheadline).lineLimit(3)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.accessibilityIdentifier("searchResult")
            }
            .overlay {
                if searching { ProgressView() }
                else if query.isEmpty { ContentUnavailableView("すべての作品を検索", systemImage: "magnifyingglass", description: Text("作品名・章名・本文・プロット・アイデア・メモが対象です")) }
                else if hits.isEmpty { ContentUnavailableView.search(text: query) }
            }
            .searchable(text: $query, placement: .automatic, prompt: "作品・本文・資料を検索")
            .navigationTitle("作品横断検索")
            .safeAreaInset(edge: .bottom) {
                if !query.isEmpty && !searching {
                    Text(hits.count == 200 ? L10n.text("先頭200件を表示しています。検索語を絞ってください。") : L10n.format("%d件", hits.count))
                        .font(.caption).foregroundStyle(.secondary).padding(8)
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
            .task(id: query) {
                let term = query
                guard !term.isEmpty else { hits = []; searching = false; return }
                searching = true
                do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                let snapshot = novels
                let found = await Task.detached(priority: .userInitiated) { LibrarySearch.find(in: snapshot, query: term) }.value
                guard !Task.isCancelled else { return }
                hits = found
                searching = false
            }
        }.frame(minWidth: 320, minHeight: 400)
    }
}
