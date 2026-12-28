import SwiftUI

/// Activity: every entry, grouped by day, newest first.
struct ActivityView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @State private var filter = 0
    @State private var query = ""
    @State private var searching = false
    @FocusState private var searchFocused: Bool

    private struct DayGroup: Identifiable {
        var day: Date
        var items: [Tx]
        var id: Date { day }
        var net: Double { items.reduce(0) { $0 + $1.signed } }
    }

    private var filtered: [Tx] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return store.sorted.filter { tx in
            (filter == 0 || (filter == 1 && tx.type == .expense) || (filter == 2 && tx.type == .income))
                && (q.isEmpty || tx.note.localizedCaseInsensitiveContains(q) || tx.categoryName.localizedCaseInsensitiveContains(q))
        }
    }

    private func groups(_ txs: [Tx]) -> [DayGroup] {
        let cal = Calendar.current
        return Dictionary(grouping: txs, by: { cal.startOfDay(for: $0.date) })
            .map { DayGroup(day: $0.key, items: $0.value) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        let list = filtered
        Page {
            header
            MastheadTitle(text: "Activity")
            KickRow(left: Fmt.entries(list.count), right: "newest first").padding(.top, 6)
            DoubleRule().padding(.top, 10)
            InkTabs(labels: ["All", "Expenses", "Income"], selection: $filter)

            if list.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Prose.plain(store.txs.isEmpty ? "Nothing recorded yet." : "Nothing matches.")
                    if store.txs.isEmpty { Text("Tap Entry to write down the first one.").font(.mono(11)).foregroundColor(Ink.muted) }
                }
                .padding(.top, 40)
            }
            ForEach(groups(list)) { g in day(g) }
        }
        .overlay(alignment: .bottomTrailing) { FabPill(title: "Entry") { nav.entry = EntryTarget(tx: nil) } }
    }

    @ViewBuilder private var header: some View {
        if searching {
            HStack(spacing: 8) {
                TextField("Search notes or categories", text: $query)
                    .font(.mono(14)).foregroundColor(Ink.ink).focused($searchFocused)
                    .autocorrectionDisabled(true).textInputAutocapitalization(.never)
                Button { query = ""; searching = false } label: {
                    Image(systemName: "xmark").font(.system(size: 15)).foregroundColor(Ink.ink).frame(width: 40, height: 40)
                }
                .buttonStyle(.plain).accessibilityLabel("Close search")
            }
            .frame(height: 40)
            .overlay(alignment: .bottom) { Rule() }
        } else {
            MastheadBar {
                Button { searching = true; searchFocused = true } label: {
                    Image(systemName: "magnifyingglass").font(.system(size: 17)).foregroundColor(Ink.ink).frame(width: 40, height: 40)
                }
                .buttonStyle(.plain).accessibilityLabel("Search")
            }
        }
    }

    @ViewBuilder private func day(_ g: DayGroup) -> some View {
        VStack(spacing: 7) {
            HStack(alignment: .lastTextBaseline) {
                Kick(Fmt.relativeDay(g.day), color: Ink.ink)
                Spacer()
                Text(Fmt.signedPlain(g.net)).font(.monoMedium(10.5)).foregroundColor(g.net >= 0 ? Ink.income : Ink.muted)
            }
            Rule()
        }
        .padding(.top, 26)
        ForEach(g.items) { tx in
            Button { nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx, showDate: false) }
                .buttonStyle(.plain)
                .contextMenu { Button(role: .destructive) { store.delete(tx) } label: { Label("Delete", systemImage: "trash") } }
        }
    }
}
