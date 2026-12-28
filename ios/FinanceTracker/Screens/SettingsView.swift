import SwiftUI
import UniformTypeIdentifiers

/// Settings: categories, and getting your entries in and out as CSV.
struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State private var message = ""
    @State private var showMessage = false
    @State private var exportURL: URL?

    private var version: String { (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ScreenHeader(title: "Settings") {
                        CircleButton(systemName: "xmark", label: "Close") { dismiss() }
                    }
                    .padding(.top, 14)
                    SectionHead("Data")
                    VStack(spacing: 0) {
                        NavigationLink { CategoriesView().environmentObject(store) } label: {
                            row("tag", "Categories", "Edit names, emojis and colours", divider: true)
                        }
                        .buttonStyle(.plain)
                        if let url = exportURL {
                            ShareLink(item: url) { row("square.and.arrow.up", "Export CSV", "Share your full history as a .csv file", divider: true) }.buttonStyle(.plain)
                        } else {
                            row("square.and.arrow.up", "Export CSV", "Nothing to export yet", divider: true).opacity(0.5)
                        }
                        Button { importing = true } label: { row("square.and.arrow.down", "Import CSV", "Load entries from a .csv file", divider: false) }.buttonStyle(.plain)
                    }
                    .listCard()
                    SectionHead("About", note: "Version " + version)
                    Prose.plain("Everything is stored on this device. No accounts, no internet, no tracking.")
                        .lineSpacing(4).fixedSize(horizontal: false, vertical: true).card()
                }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 32)
            }
            .background(PageBackground(glow: 0.7, card: true))
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear { exportURL = store.txs.isEmpty ? nil : store.exportFile() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { message = "That file could not be read."; showMessage = true; return }
            let r = store.importCSV(text)
            var summary = "Imported \(Fmt.entries(r.imported))"
            if r.skipped > 0 { summary += ", skipped \(r.skipped)" }
            if r.newCategories > 0 { summary += ", added \(r.newCategories) new categories" }
            message = summary + "."
            showMessage = true
            exportURL = store.txs.isEmpty ? nil : store.exportFile()
        }
        .alert("Import", isPresented: $showMessage) { Button("OK", role: .cancel) {} } message: { Text(message) }
    }

    private func row(_ icon: String, _ title: String, _ detail: String, divider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 16)).foregroundColor(Aura.text)
                    .frame(width: 42, height: 42).background(Circle().fill(Aura.track))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.outfitMedium(15)).foregroundColor(Aura.text).lineLimit(1)
                    Text(detail).font(.outfit(12.5)).foregroundColor(Aura.muted).lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium)).foregroundColor(Aura.muted)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            if divider { RowDivider() }
        }
        .contentShape(Rectangle())
    }
}

/// Categories: emoji in its colour, the name, and the two things you can do to it.
struct CategoriesView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var type = 0
    @State private var editing: Category?

    private var txType: TxType { type == 0 ? .expense : .income }

    var body: some View {
        let list = store.categories(txType)
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 14) {
                        CircleButton(systemName: "arrow.left", label: "Back") { dismiss() }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Categories").font(.outfitMedium(23)).foregroundColor(Aura.text)
                            Text("Emoji, names and colours for your entries.").font(.outfit(12.5)).foregroundColor(Aura.muted).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 14)
                    SegTabs(labels: ["Expenses", "Income"], selection: $type).padding(.top, 18)
                    VStack(spacing: 0) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, c in row(c, divider: i < list.count - 1) }
                    }
                    .listCard()
                    .padding(.top, 12)
                }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 16)
            }
            GhostButton(title: "Add category") { editing = Category(name: "", emoji: "", color: Defaults.palette[0], type: txType) }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 16)
        }
        .background(PageBackground(glow: 0.7, card: true))
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editing) { c in CategoryEditor(category: c).environmentObject(store).preferredColorScheme(.dark) }
    }

    private func row(_ c: Category, divider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                EmojiTile(emoji: c.emoji, color: c.color)
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.name).font(.outfitMedium(15)).foregroundColor(Aura.text).lineLimit(1)
                    HStack(spacing: 7) {
                        Circle().fill(Color(hexString: c.color)).frame(width: 8, height: 8)
                        if c.isDefault { Text("Default").font(.outfit(12.5)).foregroundColor(Aura.muted) }
                    }
                }
                Spacer(minLength: 8)
                Button { editing = c } label: {
                    Image(systemName: "pencil").font(.system(size: 16)).foregroundColor(Aura.secondary).frame(width: 40, height: 40)
                }
                .buttonStyle(.plain).accessibilityLabel("Edit")
                if !c.isDefault {
                    Button { store.delete(c) } label: {
                        Image(systemName: "trash").font(.system(size: 15)).foregroundColor(Aura.danger).frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Delete")
                }
            }
            .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 10)
            if divider { RowDivider() }
        }
    }
}

struct CategoryEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var category: Category
    @State private var problem = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(category.name.isEmpty ? "New category" : "Edit category").font(.outfitMedium(20)).foregroundColor(Aura.text)
                    Spacer()
                    Button { dismiss() } label: { LinkLabel("Cancel") }.buttonStyle(.plain)
                }
                .padding(.top, 22).padding(.horizontal, 4)
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        FormLabel("Emoji")
                        TextField("", text: $category.emoji, prompt: Text("🎮"))
                            .font(.system(size: 22)).multilineTextAlignment(.center)
                            .padding(.vertical, 12).glass(radius: 16)
                    }
                    .frame(width: 76)
                    VStack(alignment: .leading, spacing: 8) {
                        FormLabel("Name")
                        GlassField(placeholder: "e.g. Gaming", text: $category.name, size: 17)
                    }
                }
                .padding(.top, 18)
                FormLabel("Colour").padding(.top, 20)
                FlowLayout(spacing: 10, lineSpacing: 10) {
                    ForEach(Defaults.palette, id: \.self) { hex in
                        let chosen = category.color.caseInsensitiveCompare(hex) == .orderedSame
                        Button { category.color = hex } label: {
                            Circle().fill(Color(hexString: hex)).frame(width: 40, height: 40)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: chosen ? 3 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 10)
                if !problem.isEmpty { Text(problem).font(.outfit(13)).foregroundColor(Aura.expenseInk).padding(.top, 14) }
                PrimaryButton(title: "Save category") { save() }.padding(.top, 22)
            }
            .padding(.horizontal, Metrics.margin).padding(.bottom, 30)
        }
        .background(Aura.card.ignoresSafeArea())
    }

    private func save() {
        let name = category.name.trimmingCharacters(in: .whitespaces)
        if name.isEmpty { problem = "Give it a name."; return }
        var c = category
        c.name = name
        c.emoji = String(c.emoji.trimmingCharacters(in: .whitespaces).prefix(2))
        if c.emoji.isEmpty { c.emoji = c.type == .income ? "💫" : "📦" }
        store.upsert(c)
        dismiss()
    }
}
