import SwiftUI

@main struct ShioriApp: App {
    @State private var store = LibraryStore()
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
    @AppStorage("lastNovel") private var lastNovel = ""
    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                ForEach(store.novels) { novel in
                    NavigationLink(value: novel.id) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(novel.title.isEmpty ? "無題の作品" : novel.title).font(.headline)
                            Text("\(novel.chapters.count)章").font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                    .contextMenu {
                        Button("作品を複製", systemImage: "doc.on.doc") { selected = store.duplicate(novel.id) }
                    }
                }
            }
            .navigationTitle("Shiori")
            .overlay { if store.novels.isEmpty { ContentUnavailableView("物語を書きはじめる", systemImage: "book.closed", description: Text("＋から新しい作品を作成できます")) } }
            .toolbar {
                ToolbarItem(placement: .primaryAction) { Button { selected = store.create() } label: { Label("新しい作品", systemImage: "plus") }.disabled(!store.ready) }
                ToolbarItem(placement: .primaryAction) { Button { showingInfo = true } label: { Label("Info・使い方", systemImage: "info.circle") }.accessibilityIdentifier("infoButton") }
            }
        } detail: {
            if let selected, let index = store.novels.firstIndex(where: { $0.id == selected }) {
                NovelView(novel: $store.novels[index], status: store.status, changed: { store.changed(selected) }, flush: { store.flush() }, duplicate: { self.selected = store.duplicate(selected) }).id(selected)
            } else { ContentUnavailableView("あなたの物語に、続きを。", systemImage: "pencil.line", description: Text("作品を選択するか、新しく作成してください")) }
        }
        .sheet(isPresented: $showingInfo) { InfoView() }
        .onAppear { if let id = UUID(uuidString: lastNovel), store.novels.contains(where: { $0.id == id }) { selected = id } }
        .onChange(of: selected) { _, id in
            if let id { lastNovel = id.uuidString }
            store.flush()
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { store.flush() } }
        .alert("保存について", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("再試行") { store.flush() }
            Button("閉じる", role: .cancel) {}
        } message: { Text(store.errorMessage ?? "") }
    }
}
