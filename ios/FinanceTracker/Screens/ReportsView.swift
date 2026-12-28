import SwiftUI

/// Everything a report needs for one period, computed once per render.
struct ReportData {
    var period: Period
    var compare: Period
    var summary: PeriodSummary
    var compareSummary: PeriodSummary
    var spending: [CategoryStat]
    var income: [CategoryStat]
    var trend: [TrendPoint]
    var avgExpenseBefore: Double?
    var avgIncomeBefore: Double?
    var paceCurrent: [Double]
    var paceCompare: [Double]
    var weekdays: [WeekdayStat]
    var expenseNotes: [NoteStat]
    var incomeNotes: [NoteStat]
    var largestExpenses: [Tx]
    var largestIncome: [Tx]
    var flow: FlowData
    var cashFlow: [TrendPoint]
    var balance: [(period: Period, balance: Double)]

    static func build(_ txs: [Tx], _ p: Period, _ mode: CompareMode) -> ReportData {
        let cmp = p.compareTarget(mode)
        let trendCount = p.granularity == .year ? 5 : 6
        let cashCount: Int = { switch p.granularity { case .month: return 12; case .quarter: return 8; case .year: return 5 } }()
        return ReportData(
            period: p, compare: cmp,
            summary: Analytics.summary(txs, p), compareSummary: Analytics.summary(txs, cmp),
            spending: Analytics.categories(txs, p, .expense, compare: cmp),
            income: Analytics.categories(txs, p, .income, compare: cmp),
            trend: Analytics.trend(txs, p, count: trendCount),
            avgExpenseBefore: Analytics.averageBefore(txs, p, .expense, count: trendCount),
            avgIncomeBefore: Analytics.averageBefore(txs, p, .income, count: trendCount),
            paceCurrent: Analytics.cumulativeByDay(txs, p, .expense, clampToToday: p.isCurrent()),
            paceCompare: Analytics.cumulativeByDay(txs, cmp, .expense, clampToToday: false),
            weekdays: Analytics.byWeekday(txs, p, .expense),
            expenseNotes: Analytics.topNotes(txs, p, .expense), incomeNotes: Analytics.topNotes(txs, p, .income),
            largestExpenses: Analytics.largest(txs, p, .expense), largestIncome: Analytics.largest(txs, p, .income),
            flow: Analytics.flow(txs, p),
            cashFlow: Analytics.trend(txs, p, count: cashCount),
            balance: Analytics.balanceOverTime(txs))
    }
}

/// Which category the detail sheet is showing.
struct CategoryPick: Identifiable {
    var name: String
    var type: TxType
    var id: String { type.rawValue + "|" + name }
}

/// Reports. Spending and Income share one layout (a ring of the categories around the total, its change,
/// a trend, a comparison table and the detail behind it); Cash flow is an income statement with the flow
/// diagram, in-and-out bars and the balance underneath.
struct ReportsView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @State private var period = Period.currentMonth
    @State private var mode = CompareMode.previous
    @State private var tab = LaunchOptions.reportTab
    @State private var pick: CategoryPick?

    var body: some View {
        let d = ReportData.build(store.txs, period, mode)
        Page {
            ScreenHeader(title: "Reports") {
                // What this period is measured against; tap to change.
                Menu {
                    Button("Previous " + period.noun) { mode = .previous }
                    Button("Same period last year") { mode = .lastYear }
                } label: {
                    Text("vs " + d.compare.mediumLabel + " ↕").font(.outfit(13)).foregroundColor(Aura.secondary)
                        .padding(.horizontal, 14).frame(height: 36).glassCapsule()
                }
            }
            PeriodStepper(period: $period).padding(.top, 14)
            SegTabs(labels: ["Spending", "Income", "Cash flow"], selection: $tab).padding(.top, 10)
            if tab == 2 {
                CashFlowSection(d: d)
            } else if d.summary.txCount == 0 {
                Text("Nothing recorded in this period").font(.outfitMedium(17)).foregroundColor(Aura.text).card().padding(.top, 22)
            } else {
                BreakdownSection(d: d, type: tab == 0 ? .expense : .income, period: $period, pick: $pick)
            }
        }
        .sheet(item: $pick) { p in
            CategoryDetailView(name: p.name, type: p.type, period: period, compare: d.compare)
                .environmentObject(store).environmentObject(nav).preferredColorScheme(.dark)
        }
    }
}

/// "↑ +151,56 (+11%)"
private func deltaText(_ diff: Double, _ pct: Double?) -> String {
    (diff >= 0 ? "↑ " : "↓ ") + Fmt.signedPlain(diff) + (pct.map { " (" + Fmt.pct($0) + ")" } ?? "")
}

private func deltaColor(_ diff: Double, upIsGood: Bool) -> Color {
    diff == 0 ? Aura.muted : ((diff > 0) == upIsGood ? Aura.income : Aura.expenseInk)
}

// MARK: Spending and Income

struct BreakdownSection: View {
    var d: ReportData
    var type: TxType
    @Binding var period: Period
    @Binding var pick: CategoryPick?
    @EnvironmentObject private var nav: Nav
    @State private var trendPick: Int?
    @State private var ringPick: Int?

    private var isExpense: Bool { type == .expense }
    private var total: Double { isExpense ? d.summary.expense : d.summary.income }
    private var cmpTotal: Double { isExpense ? d.compareSummary.expense : d.compareSummary.income }
    private var count: Int { isExpense ? d.summary.expenseCount : d.summary.incomeCount }
    private var cats: [CategoryStat] { isExpense ? d.spending : d.income }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ring
            change
            stats
            if !cats.isEmpty {
                finding.lineSpacing(4).fixedSize(horizontal: false, vertical: true).card().padding(.top, 10)
            }
            trend
            table
            if isExpense && !d.paceCurrent.isEmpty { pace }
            if isExpense && d.weekdays.contains(where: { $0.total > 0 }) { weekday }
            notes
            largest
        }
        .onChange(of: type) { _ in trendPick = nil; ringPick = nil }
        .onChange(of: period) { _ in trendPick = nil; ringPick = nil }
    }

    /// The ring: every category as a share of the total, which sits in the middle.
    @ViewBuilder private var ring: some View {
        let segments: [RingSegment] = cats.map { RingSegment(value: $0.amount, color: Color(hexString: $0.color)) }
        let sum: Double = cats.reduce(0) { $0 + $1.amount }
        let chosen: CategoryStat? = ringPick.flatMap { $0 < cats.count ? cats[$0] : nil }
        ZStack {
            RingChart(segments: segments, total: sum, selected: $ringPick)
            Button { ringPick = nil } label: { ringCenter(chosen) }.buttonStyle(.plain)
        }
        .frame(width: 264, height: 264)
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    @ViewBuilder private func ringCenter(_ c: CategoryStat?) -> some View {
        VStack(spacing: 4) {
            if let c = c {
                Text(c.emoji).font(.system(size: 24))
                Overline(c.name)
                HeroAmount(text: Fmt.amount(c.amount), size: 42)
                Pill(Fmt.pctPlain(c.share) + " of " + (isExpense ? "spending" : "income"))
            } else {
                Overline(isExpense ? "Total spent" : "Total income")
                HeroAmount(text: Fmt.amount(total), size: 42)
                Pill(Fmt.entries(count))
            }
        }
        .frame(width: 176, height: 176)
        .contentShape(Circle())
    }

    /// The change against the comparison period.
    @ViewBuilder private var change: some View {
        let diff = total - cmpTotal
        HStack(spacing: 8) {
            if cmpTotal == 0 && total == 0 {
                Pill("—")
                Text("nothing to compare").font(.outfit(13)).foregroundColor(Aura.muted)
            } else if diff == 0 {
                Pill("No change")
                Text("vs " + d.compare.mediumLabel).font(.outfit(13)).foregroundColor(Aura.muted)
            } else {
                Pill.verdict(deltaText(diff, Analytics.pctChange(total, cmpTotal)), good: (diff > 0) != isExpense)
                Text("vs " + d.compare.mediumLabel).font(.outfit(13)).foregroundColor(Aura.muted).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var stats: some View {
        let perDay: Double = isExpense ? d.summary.avgExpensePerDay : d.summary.income / Double(max(d.period.daysElapsed(), 1))
        let perEntry: Double = isExpense ? d.summary.avgExpensePerTx : d.summary.avgIncomePerTx
        let onPace = isExpense && d.period.isCurrent()
        return HStack(spacing: 8) {
            StatCard(label: "Per day", value: Fmt.plain(perDay))
            StatCard(label: "Per entry", value: Fmt.plain(perEntry))
            StatCard(label: onPace ? "On pace for" : "Entries", value: onPace ? Fmt.plain(d.summary.projectedExpense) : String(count))
        }
        .padding(.top, 16)
    }

    /// How much the biggest category accounts for, and what is left without it.
    private var finding: Text {
        guard let top = cats.first else { return Text("") }
        var parts: [Text] = [Prose.plain("\(top.name) is "), Prose.figure(Fmt.pctPlain(top.share)), Prose.plain(" of the \(d.period.noun).")]
        let restCount = count - top.count
        let hasRest = cats.count > 1 && restCount > 0
        if hasRest {
            parts.append(Prose.plain(isExpense ? " Take it out and you spent " : " The rest brought in "))
            parts.append(Prose.figure(Fmt.amount(total - top.amount)))
            parts.append(Prose.plain(" across \(Fmt.entries(restCount))"))
        }
        let diff = total - cmpTotal
        if cmpTotal > 0 && diff != 0 {
            let direction = diff > 0 ? "more" : "less"
            parts.append(Prose.plain(hasRest ? ", " : " Overall "))
            parts.append(Prose.flag("\(Fmt.amount(abs(diff))) \(direction)", good: (diff > 0) != isExpense))
            parts.append(Prose.plain(" than in \(d.compare.mediumLabel)"))
        }
        parts.append(Prose.plain("."))
        return Prose.join(parts)
    }

    @ViewBuilder private var trend: some View {
        let pts = d.trend
        let avg = isExpense ? d.avgExpenseBefore : d.avgIncomeBefore
        let span: String = "last \(pts.count) \(d.period.noun)s"
        let bars: [ChartBar] = pts.enumerated().map { i, p in ChartBar(label: p.period.shortLabel, value: isExpense ? p.expense : p.income, solid: i == pts.count - 1) }
        SectionHead("Trend", note: span)
        VStack(alignment: .leading, spacing: 10) {
            BarChart(bars: bars, average: avg, selected: $trendPick)
            HStack {
                trendCaption(pts)
                Spacer()
                if let a = avg { Text("· · ·  avg " + Fmt.chart(a)).font(.outfit(12)).foregroundColor(Aura.expenseInk) }
            }
        }
        .card()
    }

    @ViewBuilder private func trendCaption(_ pts: [TrendPoint]) -> some View {
        if let i = trendPick, i < pts.count {
            let p = pts[i]
            let line: String = "\(p.period.label) · \(Fmt.amount(isExpense ? p.expense : p.income))"
            if i != pts.count - 1 {
                // First tap prints the figure; tapping the caption opens that period.
                Button { period = p.period } label: { Text(line + "  ·  open →").font(.outfit(12)).foregroundColor(Aura.text) }.buttonStyle(.plain)
            } else {
                Text(line).font(.outfit(12)).foregroundColor(Aura.text)
            }
        } else {
            Text("Tap a bar").font(.outfit(12)).foregroundColor(Aura.muted)
        }
    }

    // The comparison table: name | this period | comparison | change
    private func changeCell(_ cur: Double, _ prev: Double) -> (String, Color) {
        let diff = cur - prev
        if prev == 0 && cur > 0 { return ("new", Aura.muted) }
        if diff == 0 { return ("—", Aura.muted) }
        return (Fmt.signedPlain(diff), deltaColor(diff, upIsGood: !isExpense))
    }

    @ViewBuilder private func cells(_ cur: Double, _ prev: Double, strong: Bool) -> some View {
        let ch = changeCell(cur, prev)
        Text(Fmt.plain(cur)).font(strong ? .outfitMedium(14) : .outfit(14)).monospacedDigit().foregroundColor(Aura.text).frame(width: 66, alignment: .trailing)
        Text(prev > 0 ? Fmt.plain(prev) : "—").font(.outfit(12)).monospacedDigit().foregroundColor(Aura.muted).frame(width: 58, alignment: .trailing)
        Text(ch.0).font(.outfit(12)).monospacedDigit().foregroundColor(ch.1).frame(width: 54, alignment: .trailing)
    }

    private func columnHead(_ text: String, _ width: CGFloat, _ color: Color = Aura.muted) -> some View {
        Text(text).font(.outfit(11)).foregroundColor(color).lineLimit(1).frame(width: width, alignment: .trailing)
    }

    @ViewBuilder private var table: some View {
        let same = d.period.shortLabel == d.compare.shortLabel
        let top = cats.first?.amount ?? 0
        let inUse: String = "\(cats.count) in use"
        SectionHead(isExpense ? "By category" : "By source", note: inUse)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Spacer()
                columnHead(same ? d.period.mediumLabel : d.period.shortLabel, 66, Aura.secondary)
                columnHead(same ? d.compare.mediumLabel : d.compare.shortLabel, 58)
                columnHead("Change", 54)
            }
            .padding(.bottom, 4)
            ForEach(cats) { c in
                Button { pick = CategoryPick(name: c.name, type: type) } label: {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(alignment: .center, spacing: 0) {
                            Circle().fill(Color(hexString: c.color)).frame(width: 8, height: 8).padding(.trailing, 9)
                            Text(c.name).font(.outfitMedium(15)).foregroundColor(Aura.text).lineLimit(1)
                            Spacer(minLength: 4)
                            cells(c.amount, c.compareAmount, strong: false)
                        }
                        ShareBar(fraction: top > 0 ? c.amount / top : 0, color: Color(hexString: c.color))
                    }
                    .padding(.vertical, 12).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Rectangle().fill(Aura.divider).frame(height: 1)
            HStack(alignment: .center, spacing: 0) {
                Text("Total").font(.outfitMedium(15)).foregroundColor(Aura.text)
                Spacer(minLength: 4)
                cells(cats.reduce(0) { $0 + $1.amount }, cats.reduce(0) { $0 + $1.compareAmount }, strong: true)
            }
            .padding(.top, 12).padding(.bottom, 2)
        }
        .card(padding: 14)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 3)
            Text(text).font(.outfit(12)).foregroundColor(Aura.muted)
        }
        .padding(.trailing, 8)
    }

    @ViewBuilder private var pace: some View {
        let slots = max(d.period.dayCount, d.compare.dayCount)
        let projecting = d.period.isCurrent() && d.paceCurrent.count < slots
        let labels: [(Int, String)] = Array(Set([0, slots / 4, slots / 2, slots * 3 / 4, slots - 1])).sorted().map { ($0, String($0 + 1)) }
        SectionHead("Pace", note: "cumulative, by day")
        VStack(alignment: .leading, spacing: 0) {
            LineChart(main: d.paceCurrent, compare: d.paceCompare, projection: projecting ? d.summary.projectedExpense : nil,
                      projectionLabel: Fmt.chart(d.summary.projectedExpense), slots: slots, stepped: true, xLabels: labels, warm: true)
            HStack(spacing: 0) {
                legend(Aura.accentStart, d.period.mediumLabel)
                legend(Aura.prev, d.compare.mediumLabel)
                if projecting { legend(Aura.expense, "At this pace") }
            }
            .padding(.top, 8)
            if let now = d.paceCurrent.last, d.paceCurrent.count - 1 < d.paceCompare.count, d.paceCompare[d.paceCurrent.count - 1] > 0 {
                let diff = now - d.paceCompare[d.paceCurrent.count - 1]
                let lead: String = d.period.isCurrent() ? "Day \(d.paceCurrent.count): " : "By the end: "
                let gap: String = "\(Fmt.amount(abs(diff))) \(diff >= 0 ? "ahead" : "behind")"
                Prose.join([Prose.plain(lead), Prose.figure(gap), Prose.plain(" of the same point in \(d.compare.mediumLabel).")])
                    .lineSpacing(4).padding(.top, 14).fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    @ViewBuilder private var weekday: some View {
        let peak = d.weekdays.max { $0.average < $1.average }
        let bars: [ChartBar] = d.weekdays.map { ChartBar(label: $0.label, value: $0.average, solid: $0.weekday == peak?.weekday) }
        SectionHead("By weekday", note: "average per day")
        VStack(alignment: .leading, spacing: 0) {
            BarChart(bars: bars, selected: .constant(nil), height: 140).allowsHitTesting(false)
            if let p = peak, p.average > 0 {
                Prose.join([Prose.figure(p.label), Prose.plain(" costs you the most: about "), Prose.figure(Fmt.amount(p.average)), Prose.plain(" each.")])
                    .lineSpacing(4).padding(.top, 12)
            }
        }
        .card()
    }

    @ViewBuilder private var notes: some View {
        let list = isExpense ? d.expenseNotes : d.incomeNotes
        if !list.isEmpty {
            SectionHead("Top notes", note: "by total")
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, n in
                    NameRow(title: n.label, detail: Fmt.entries(n.count), value: Fmt.amount(n.amount), valueColor: Aura.text, detailColor: Aura.muted,
                            struck: false, divider: i < list.count - 1) {
                        EmojiTile(emoji: n.emoji, color: n.color)
                    }
                }
            }
            .listCard()
        }
    }

    @ViewBuilder private var largest: some View {
        let list = isExpense ? d.largestExpenses : d.largestIncome
        if !list.isEmpty {
            SectionHead("Largest entries")
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, tx in
                    Button { nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx, divider: i < list.count - 1) }.buttonStyle(.plain)
                }
            }
            .listCard()
        }
    }
}

// MARK: Cash flow

struct CashFlowSection: View {
    var d: ReportData
    @State private var pairPick: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            statement
            SectionHead("Where it went", note: "income → use")
            VStack(alignment: .leading, spacing: 8) {
                Text(flowNote).font(.outfit(12)).foregroundColor(Aura.muted).padding(.leading, 8)
                FlowChart(data: d.flow)
            }
            .card(padding: 8)
            inAndOut
            balance
        }
    }

    private var flowNote: String {
        if d.flow.sources.isEmpty && d.flow.targets.isEmpty { return "Nothing recorded in this period" }
        if d.flow.deficit > 0 { return "Spending exceeded income by " + Fmt.amount(d.flow.deficit) }
        return "Income on the left, what it paid for on the right"
    }

    @ViewBuilder private var head: some View {
        let s = d.summary, c = d.compareSummary
        let dayLine: String = d.period.isCurrent() ? "Day \(d.period.daysElapsed()) of \(d.period.dayCount)" : "\(d.period.dayCount) days"
        VStack(spacing: 6) {
            Overline("Net this period")
            HeroAmount(text: Fmt.signed(s.net), size: 52)
            verdict(s)
            HStack(spacing: 10) {
                if c.txCount > 0 {
                    let diff = s.net - c.net
                    Text(deltaText(diff, nil) + " vs " + d.compare.mediumLabel).font(.outfitMedium(13)).foregroundColor(deltaColor(diff, upIsGood: true)).lineLimit(1)
                }
                Text(dayLine).font(.outfit(13)).foregroundColor(Aura.muted)
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20).padding(.horizontal, 16)
        .glass()
        .padding(.top, 14)
    }

    /// Saved or overspent.
    private func verdict(_ s: PeriodSummary) -> Pill {
        guard let rate = s.savingsRate else { return Pill("No income recorded") }
        return rate >= 0 ? Pill.verdict("Saved " + Fmt.pctPlain(rate) + " of income", good: true)
                         : Pill.verdict("Overspent by " + Fmt.pctPlain(-rate), good: false)
    }

    @ViewBuilder private var statement: some View {
        let s = d.summary
        SectionHead("Income statement", note: d.period.label)
        VStack(alignment: .leading, spacing: 0) {
            Group {
                Overline("Income").padding(.bottom, 2)
                ForEach(d.income) { StatLine(label: $0.name, value: Fmt.plain($0.amount), dot: Color(hexString: $0.color)) }
                Rectangle().fill(Aura.divider).frame(height: 1).padding(.top, 4)
                StatLine(label: "Total income", value: Fmt.plain(s.income), strong: true, color: Aura.income)
            }
            Overline("Spending").padding(.top, 14).padding(.bottom, 2)
            ForEach(d.spending) { StatLine(label: $0.name, value: Fmt.plain($0.amount), dot: Color(hexString: $0.color)) }
            Rectangle().fill(Aura.divider).frame(height: 1).padding(.top, 4)
            StatLine(label: "Total spending", value: Fmt.plain(s.expense), strong: true)
            Rectangle().fill(Aura.divider).frame(height: 1).padding(.top, 4)
            StatLine(label: s.net >= 0 ? "Net saved" : "Net overspent", value: Fmt.signedPlain(s.net), strong: true,
                     color: s.net >= 0 ? Aura.income : Aura.expenseInk, large: true)
        }
        .card(padding: 14)
    }

    private func dotLegend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text).font(.outfit(12)).foregroundColor(Aura.muted)
        }
        .padding(.trailing, 8)
    }

    @ViewBuilder private var inAndOut: some View {
        let pts = d.cashFlow
        let span: String = "last \(pts.count) \(d.period.noun)s"
        let bars: [ChartBar] = pts.enumerated().map { i, p in ChartBar(label: p.period.shortLabel, value: p.income, second: p.expense, solid: i == pts.count - 1) }
        SectionHead("In and out", note: span)
        VStack(alignment: .leading, spacing: 8) {
            BarChart(bars: bars, showValues: false, selected: $pairPick)
            HStack(spacing: 0) {
                dotLegend(Aura.income, "Income")
                dotLegend(Aura.expense, "Spending")
            }
            Text(pairCaption(pts)).font(.outfit(12)).foregroundColor(Aura.muted)
        }
        .card()
    }

    private func pairCaption(_ pts: [TrendPoint]) -> String {
        guard let i = pairPick, i < pts.count else { return "Tap a pair to read that " + d.period.noun }
        let p = pts[i]
        return "\(p.period.mediumLabel) · in \(Fmt.chart(p.income)) · out \(Fmt.chart(p.expense)) · net \(Fmt.signedPlain(p.net))"
    }

    @ViewBuilder private var balance: some View {
        let pts = d.balance
        if let now = pts.last {
            let n = pts.count
            let picks: [Int] = n <= 7 ? Array(0..<n) : Array(Set([0, n / 4, n / 2, n * 3 / 4, n - 1])).sorted()
            let labels: [(Int, String)] = picks.map { ($0, pts[$0].period.shortLabel) }
            SectionHead("Balance", note: "all accounts")
            VStack(alignment: .leading, spacing: 10) {
                LineChart(main: pts.map { $0.balance }, slots: n, xLabels: labels,
                          showScale: false, showDots: n <= 14, endLabel: Fmt.plain(now.balance), height: 160)
                Prose.join([Prose.plain("Now: "), Prose.figure(Fmt.amount(now.balance)), Prose.plain(".")])
            }
            .card()
        }
    }
}
