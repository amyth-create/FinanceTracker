import SwiftUI

/// Activity: every entry, grouped by day into glass cards, newest first.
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
        Page(glow: 0.7) {
            header(list.count)
            SegTabs(labels: ["All", "Expenses", "Income"], selection: $filter).padding(.top, 14)
            if list.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.txs.isEmpty ? "Nothing recorded yet." : "Nothing matches.").font(.outfitMedium(17)).foregroundColor(Aura.text)
                    if store.txs.isEmpty { Text("Tap + to write down the first one.").font(.outfit(14)).foregroundColor(Aura.muted) }
                }
                .card()
                .padding(.top, 22)
            }
            // Lazy: a real history is thousands of rows, and only the days on screen need building.
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(groups(list)) { g in day(g) }
            }
        }
    }

    @ViewBuilder private func header(_ count: Int) -> some View {
        if searching {
            HStack(spacing: 4) {
                TextField("", text: $query, prompt: Text("Search notes or categories").foregroundColor(Aura.muted))
                    .font(.outfit(15)).foregroundColor(Aura.text).focused($searchFocused)
                    .autocorrectionDisabled(true).textInputAutocapitalization(.never)
                PillIcon(systemName: "xmark", label: "Close search") { query = ""; searching = false }
            }
            .padding(.leading, 18).padding(.trailing, 2)
            .frame(height: 44)
            .glassCapsule()
        } else {
            ScreenHeader(kicker: Fmt.entries(count), title: "Activity") {
                HStack(spacing: 0) {
                    PillIcon(systemName: "magnifyingglass", label: "Search") { searching = true; searchFocused = true }
                }
                .padding(.horizontal, 2)
                .glassCapsule()
            }
        }
    }

    @ViewBuilder private func day(_ g: DayGroup) -> some View {
        HStack(alignment: .center) {
            Text(Fmt.relativeDay(g.day)).font(.outfitMedium(15)).foregroundColor(Aura.text)
            Spacer()
            Text(Fmt.signed(g.net)).font(.outfit(13)).monospacedDigit().foregroundColor(g.net >= 0 ? Aura.income : Aura.muted)
        }
        .padding(.horizontal, 6).padding(.top, 22).padding(.bottom, 10)
        VStack(spacing: 0) {
            ForEach(Array(g.items.enumerated()), id: \.element.id) { i, tx in
                Button { nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx, showDate: false, divider: i < g.items.count - 1) }
                    .buttonStyle(.plain)
                    .contextMenu { Button(role: .destructive) { store.delete(tx) } label: { Label("Delete", systemImage: "trash") } }
            }
        }
        .listCard()
    }
}
