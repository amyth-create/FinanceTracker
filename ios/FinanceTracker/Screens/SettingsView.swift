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
                    HStack {
                        Kick("Finance Tracker", color: Ink.ink); Spacer()
                        Button { dismiss() } label: { LinkLabel("Close") }.buttonStyle(.plain)
                    }
                    .frame(minHeight: 40).padding(.top, 8)
                    MastheadTitle(text: "Settings", size: 54)
                    DoubleRule().padding(.top, 8)

                    SectionHead("Data").padding(.top, -12)
                    NavigationLink { CategoriesView().environmentObject(store) } label: {
                        row("Categories", "Edit names, emojis and colours")
                    }
                    .buttonStyle(.plain)
                    if let url = exportURL {
                        ShareLink(item: url) { row("Export CSV", "Share your full history as a .csv file") }.buttonStyle(.plain)
                    } else {
                        row("Export CSV", "Nothing to export yet").opacity(0.5)
                    }
                    Button { importing = true } label: { row("Import CSV", "Load entries from a .csv file") }.buttonStyle(.plain)

                    SectionHead("About", note: "version " + version)
                    Prose.plain("Everything is stored on this device. No accounts, no internet, no tracking.")
                        .lineSpacing(2).padding(.top, 14).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 32)
            }
            .background(Ink.bg.ignoresSafeArea())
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

    private func row(_ title: String, _ detail: String) -> some View {
        NameRow(title: title, detail: detail, value: "→")
    }
}

/// Categories: the one place a category shows its emoji and colour, because this is where you choose them.
struct CategoriesView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var type = 0
    @State private var editing: Category?

    private var txType: TxType { type == 0 ? .expense : .income }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "arrow.left").font(.system(size: 18)).foregroundColor(Ink.ink).frame(width: 40, height: 40)
                        }
                        .buttonStyle(.plain).accessibilityLabel("Back")
                        Kick("Finance Tracker", color: Ink.ink)
                        Spacer()
                    }
                    .padding(.leading, -10).padding(.top, 8)
                    MastheadTitle(text: "Categories", size: 54)
                    Text("Emoji, names and colours for your entries.").font(.mono(11)).foregroundColor(Ink.muted).padding(.top, 2)
                    DoubleRule().padding(.top, 10)
                    InkTabs(labels: ["Expenses", "Income"], selection: $type)
                    ForEach(store.categories(txType)) { c in row(c) }
                }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 16)
            }
            Button { editing = Category(name: "", emoji: "", color: Defaults.palette[0], type: txType) } label: {
                Text("+ ADD CATEGORY").font(.monoMedium(11)).tracking(1.5).foregroundColor(Ink.ink)
                    .frame(maxWidth: .infinity).frame(height: 52).overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 1))
            }
            .buttonStyle(.plain).padding(.horizontal, Metrics.margin).padding(.bottom, 16)
        }
        .background(Ink.bg.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editing) { c in CategoryEditor(category: c).environmentObject(store) }
    }

    private func row(_ c: Category) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(c.emoji).font(.system(size: 20)).frame(width: 30).padding(.trailing, 10)
                VStack(alignment: .leading, spacing: 4) {
                    Text(c.name).font(.serif(20)).foregroundColor(Ink.ink).lineLimit(1)
                    HStack(spacing: 8) {
                        Rectangle().fill(Color(hexString: c.color)).frame(width: 14, height: 4)
                        if c.isDefault { Text("Default").font(.mono(10)).foregroundColor(Ink.muted) }
                    }
                }
                Spacer(minLength: 8)
                Button { editing = c } label: {
                    Image(systemName: "pencil").font(.system(size: 17)).foregroundColor(Ink.secondary).frame(width: 40, height: 40)
                }
                .buttonStyle(.plain).accessibilityLabel("Edit")
                if !c.isDefault {
                    Button { store.delete(c) } label: {
                        Image(systemName: "trash").font(.system(size: 16)).foregroundColor(Ink.expense).frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Delete")
                }
            }
            .padding(.vertical, 7)
            DottedRule()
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
                    Text(category.name.isEmpty ? "New category" : "Edit category").font(.serifItalic(30)).foregroundColor(Ink.ink)
                    Spacer()
                    Button { dismiss() } label: { LinkLabel("Cancel") }.buttonStyle(.plain)
                }
                .padding(.top, 22)
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 0) {
                        Kick("Emoji")
                        TextField("🎮", text: $category.emoji).font(.system(size: 24)).multilineTextAlignment(.center).padding(.vertical, 8)
                        Rule()
                    }
                    .frame(width: 72)
                    VStack(alignment: .leading, spacing: 0) {
                        Kick("Name")
                        TextField("e.g. Gaming", text: $category.name).font(.serif(22)).foregroundColor(Ink.ink).padding(.vertical, 9)
                        Rule()
                    }
                }
                .padding(.top, 18)
                Kick("Colour").padding(.top, 20)
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(Defaults.palette, id: \.self) { hex in
                        Button { category.color = hex } label: {
                            Rectangle().fill(Color(hexString: hex)).frame(width: 44, height: 34)
                                .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: category.color.caseInsensitiveCompare(hex) == .orderedSame ? 3 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 8)
                if !problem.isEmpty { Text(problem).font(.mono(11)).foregroundColor(Ink.expense).padding(.top, 14) }
                PrimaryButton(title: "Save category") { save() }.padding(.top, 22)
            }
            .padding(.horizontal, Metrics.margin).padding(.bottom, 30)
        }
        .background(Ink.card.ignoresSafeArea())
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
