import SwiftUI

/// Drill-down for one category within the report's period.
struct CategoryDetailView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.dismiss) private var dismiss

    var name: String
    var type: TxType
    var period: Period
    var compare: Period

    var body: some View {
        let txs = store.txs
        let all = Analytics.inPeriod(txs, period).filter { $0.type == type }
        let mine = all.filter { $0.categoryName == name }.sorted { $0.date > $1.date }
        let total = mine.reduce(0) { $0 + $1.amount }
        let typeTotal = all.reduce(0) { $0 + $1.amount }
        let cmpTotal = Analytics.inPeriod(txs, compare).filter { $0.type == type && $0.categoryName == name }.reduce(0) { $0 + $1.amount }
        let history = (0..<6).reversed().map { back -> InkBar in
            let per = period.shift(-back)
            let v = Analytics.inPeriod(txs, per).filter { $0.type == type && $0.categoryName == name }.reduce(0) { $0 + $1.amount }
            return InkBar(label: per.shortLabel, value: v, solid: back == 0)
        }
        let diff = total - cmpTotal
        let good = (diff > 0) != (type == .expense)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .lastTextBaseline) {
                    Text(name).font(.serifItalic(30)).foregroundColor(Ink.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 8)
                    Button { dismiss() } label: { LinkLabel("Close") }.buttonStyle(.plain)
                }
                .padding(.top, 22)
                KickRow(left: period.label, right: Fmt.entries(mine.count)).padding(.top, 4)
                HeroAmount(text: Fmt.amount(total), size: 54).padding(.top, 6)
                Rule().padding(.top, 8)
                Group {
                    LedgerRow(label: "Share of " + (type == .expense ? "spending" : "income"), value: Fmt.pctPlain(typeTotal > 0 ? total / typeTotal : 0))
                    LedgerRow(label: "Average each", value: Fmt.plain(mine.isEmpty ? 0 : total / Double(mine.count)))
                    LedgerRow(label: "vs " + compare.mediumLabel,
                              value: cmpTotal > 0 ? (diff == 0 ? "—" : Fmt.pct(diff / cmpTotal)) : (total > 0 ? "new" : "—"),
                              color: cmpTotal > 0 && diff != 0 ? (good ? Ink.income : Ink.expense) : Ink.ink)
                }

                SectionHead("History", note: "last 6 " + period.noun + "s")
                InkBarChart(bars: history, selected: .constant(nil), height: 140).allowsHitTesting(false).padding(.top, 12)

                SectionHead("Entries")
                ForEach(mine) { tx in
                    Button { dismiss(); nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx) }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Metrics.margin).padding(.bottom, 30)
        }
        .background(Ink.card.ignoresSafeArea())
    }
}
