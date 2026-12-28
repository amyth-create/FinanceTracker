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
        let history = (0..<6).reversed().map { back -> ChartBar in
            let per = period.shift(-back)
            let v = Analytics.inPeriod(txs, per).filter { $0.type == type && $0.categoryName == name }.reduce(0) { $0 + $1.amount }
            return ChartBar(label: per.shortLabel, value: v, solid: back == 0)
        }
        let diff = total - cmpTotal
        let good = (diff > 0) != (type == .expense)
        let vsValue: String = cmpTotal > 0 ? (diff == 0 ? "—" : Fmt.pct(diff / cmpTotal)) : (total > 0 ? "new" : "—")
        let vsColor: Color = (cmpTotal > 0 && diff != 0) ? (good ? Aura.income : Aura.expenseInk) : Aura.text
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 12) {
                    EmojiTile(emoji: mine.first?.categoryEmoji ?? "📦", color: mine.first?.categoryColor, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(.outfitMedium(19)).foregroundColor(Aura.text).lineLimit(1).minimumScaleFactor(0.7)
                        Text(period.label).font(.outfit(12.5)).foregroundColor(Aura.muted)
                    }
                    Spacer(minLength: 8)
                    CircleButton(systemName: "xmark", label: "Close") { dismiss() }
                }
                .padding(.top, 22).padding(.horizontal, 4)
                VStack(spacing: 4) {
                    Overline(Fmt.entries(mine.count))
                    HeroAmount(text: Fmt.amount(total), size: 44)
                }
                .padding(.top, 16)
                VStack(spacing: 0) {
                    StatLine(label: "Share of " + (type == .expense ? "spending" : "income"), value: Fmt.pctPlain(typeTotal > 0 ? total / typeTotal : 0))
                    StatLine(label: "Average each", value: Fmt.plain(mine.isEmpty ? 0 : total / Double(mine.count)))
                    StatLine(label: "vs " + compare.mediumLabel, value: vsValue, color: vsColor)
                }
                .card(padding: 14)
                .padding(.top, 14)
                SectionHead("History", note: "last 6 " + period.noun + "s")
                BarChart(bars: history, selected: .constant(nil), height: 140).allowsHitTesting(false).card()
                SectionHead("Entries")
                VStack(spacing: 0) {
                    ForEach(Array(mine.enumerated()), id: \.element.id) { i, tx in
                        Button { dismiss(); nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx, divider: i < mine.count - 1) }.buttonStyle(.plain)
                    }
                }
                .listCard()
            }
            .padding(.horizontal, Metrics.margin).padding(.bottom, 30)
        }
        .background(Aura.card.ignoresSafeArea())
    }
}
