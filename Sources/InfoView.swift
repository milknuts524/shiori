import SwiftUI

struct InfoView: View {
    @Environment(\.dismiss) private var dismiss
    private var guide: String {
        guard let url = Bundle.main.url(forResource: Bundle.main.preferredLocalizations.first == "en" ? "README.en" : "README", withExtension: "md"), let text = try? String(contentsOf: url, encoding: .utf8) else { return "Small Writer\n" + L10n.text("小説を書くためのローカルファーストアプリです。") }
        return text
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(guide.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, paragraph in
                        if paragraph.hasPrefix("# ") {
                            Text(String(paragraph.dropFirst(2))).font(.largeTitle.bold())
                        } else if paragraph.hasPrefix("## ") {
                            Text(String(paragraph.dropFirst(3))).font(.title3.bold()).padding(.top, 12)
                        } else {
                            Text(.init(paragraph)).lineSpacing(5)
                        }
                    }
                    Divider().padding(.top, 20)
                    Text("All rights @milknuts")
                        .font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .accessibilityIdentifier("rightsNotice")
                }
                .frame(maxWidth: 680, alignment: .leading).padding(24).textSelection(.enabled)
            }
            .navigationTitle("Info・使い方")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
        }
        #if os(macOS)
        .frame(minWidth: 300, minHeight: 400)
        #endif
    }
}
