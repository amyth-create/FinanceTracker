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

/// Reports, drawn as a printed statement. Spending and Income share one layout; Cash flow is an income statement.
struct ReportsView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @State private var period = Period.currentMonth
    @State private var mode = CompareMode.previous
    @State private var tab = LaunchOptions.reportTab
    @State private var pick: CategoryPick?

    var body: some View {
        let d = ReportData.build(store.txs, period, mode)
        Page(bottomSpace: 40) {
            MastheadBar {
                Menu {
                    Button("Previous " + period.noun) { mode = .previous }
                    Button("Same period last year") { mode = .lastYear }
                } label: { LinkLabel("vs " + d.compare.mediumLabel + " ↕") }
            }
            MastheadTitle(text: "Reports")
            PeriodStepper(period: $period)
            DoubleRule().padding(.top, 6)
            InkTabs(labels: ["Spending", "Income", "Cash flow"], selection: $tab)

            if tab == 2 {
                CashFlowSection(d: d)
            } else if d.summary.txCount == 0 {
                Prose.plain("Nothing recorded in this period.").padding(.vertical, 48)
            } else {
                BreakdownSection(d: d, type: tab == 0 ? .expense : .income, period: $period, pick: $pick)
            }
            EndMark()
        }
        .sheet(item: $pick) { p in
            CategoryDetailView(name: p.name, type: p.type, period: period, compare: d.compare).environmentObject(store).environmentObject(nav)
        }
    }
}

/// "↑ +151,56 (+11%)"
private func deltaText(_ diff: Double, _ pct: Double?) -> String {
    (diff >= 0 ? "↑ " : "↓ ") + Fmt.signedPlain(diff) + (pct.map { " (" + Fmt.pct($0) + ")" } ?? "")
}

private func deltaColor(_ diff: Double, upIsGood: Bool) -> Color {
    diff == 0 ? Ink.muted : ((diff > 0) == upIsGood ? Ink.income : Ink.expense)
}

// MARK: Spending and Income

struct BreakdownSection: View {
    var d: ReportData
    var type: TxType
    @Binding var period: Period
    @Binding var pick: CategoryPick?
    @EnvironmentObject private var nav: Nav
    @State private var trendPick: Int?

    private var isExpense: Bool { type == .expense }
    private var total: Double { isExpense ? d.summary.expense : d.summary.income }
    private var cmpTotal: Double { isExpense ? d.compareSummary.expense : d.compareSummary.income }
    private var count: Int { isExpense ? d.summary.expenseCount : d.summary.incomeCount }
    private var cats: [CategoryStat] { isExpense ? d.spending : d.income }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            if !cats.isEmpty {
                finding.lineSpacing(2).padding(.top, 18).fixedSize(horizontal: false, vertical: true)
            }
            trend
            table
            if isExpense && !d.paceCurrent.isEmpty { pace }
            if isExpense && d.weekdays.contains(where: { $0.total > 0 }) { weekday }
            notes
            largest
        }
        .onChange(of: type) { _ in trendPick = nil }
        .onChange(of: period) { _ in trendPick = nil }
    }

    @ViewBuilder private var head: some View {
        let diff = total - cmpTotal
        KickRow(left: isExpense ? "Total spent" : "Total income", right: Fmt.entries(count)).padding(.top, 14)
        HeroAmount(text: Fmt.amount(total)).padding(.top, 2)
        HStack(spacing: 8) {
            if cmpTotal == 0 && total == 0 {
                Text("—").font(.monoMedium(12)).foregroundColor(Ink.muted)
            } else if diff == 0 {
                Text("No change vs " + d.compare.mediumLabel).font(.mono(12)).foregroundColor(Ink.muted)
            } else {
                Text(deltaText(diff, Analytics.pctChange(total, cmpTotal))).font(.monoMedium(12)).foregroundColor(deltaColor(diff, upIsGood: !isExpense))
                Text(verbatim: "vs \(d.compare.mediumLabel) · \(Fmt.plain(cmpTotal))").font(.mono(12)).foregroundColor(Ink.muted).lineLimit(1)
            }
        }
        .padding(.top, 2)
        Rule().padding(.top, 12)
        LedgerRow(label: "Per day", value: Fmt.plain(isExpense ? d.summary.avgExpensePerDay : d.summary.income / Double(max(d.period.daysElapsed(), 1))))
        LedgerRow(label: "Per entry", value: Fmt.plain(isExpense ? d.summary.avgExpensePerTx : d.summary.avgIncomePerTx))
        if isExpense && d.period.isCurrent() {
            LedgerRow(label: "On pace for the " + d.period.noun, value: Fmt.plain(d.summary.projectedExpense))
        } else {
            LedgerRow(label: "Entries", value: String(count))
        }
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
        SectionHead("Trend", note: span)
        InkBarChart(bars: pts.enumerated().map { i, p in InkBar(label: p.period.shortLabel, value: isExpense ? p.expense : p.income, solid: i == pts.count - 1) },
                    average: avg, selected: $trendPick)
            .padding(.top, 12)
        HStack {
            if let i = trendPick, i < pts.count {
                let p = pts[i]
                let line: String = "\(p.period.label) · \(Fmt.amount(isExpense ? p.expense : p.income))"
                if i != pts.count - 1 {
                    // First tap prints the figure; tapping the caption opens that period.
                    Button { period = p.period } label: { Text(line + "  ·  open →").font(.mono(10.5)).foregroundColor(Ink.ink) }.buttonStyle(.plain)
                } else {
                    Text(line).font(.mono(10.5)).foregroundColor(Ink.ink)
                }
            } else {
                Text("Tap a bar").font(.mono(10.5)).foregroundColor(Ink.muted)
            }
            Spacer()
            if let a = avg { Text("· · · avg " + Fmt.chart(a)).font(.mono(10.5)).foregroundColor(Ink.expense) }
        }
        .padding(.top, 10)
    }

    // The comparison table: name | this period | comparison | change
    private func change(_ cur: Double, _ prev: Double) -> (String, Color) {
        let diff = cur - prev
        if prev == 0 && cur > 0 { return ("new", Ink.muted) }
        if diff == 0 { return ("—", Ink.muted) }
        return (Fmt.signedPlain(diff), deltaColor(diff, upIsGood: !isExpense))
    }

    @ViewBuilder private func cells(_ cur: Double, _ prev: Double, strong: Bool) -> some View {
        let ch = change(cur, prev)
        Text(Fmt.plain(cur)).font(strong ? .monoSemibold(12) : .monoMedium(12)).foregroundColor(Ink.ink).frame(width: 68, alignment: .trailing)
        Text(prev > 0 ? Fmt.plain(prev) : "—").font(.mono(10.5)).foregroundColor(Ink.muted).frame(width: 60, alignment: .trailing)
        Text(ch.0).font(.mono(10.5)).foregroundColor(ch.1).frame(width: 54, alignment: .trailing)
    }

    @ViewBuilder private var table: some View {
        let same = d.period.shortLabel == d.compare.shortLabel
        let top = cats.first?.amount ?? 0
        let inUse: String = "\(cats.count) in use"
        SectionHead(isExpense ? "By category" : "By source", note: inUse)
        HStack(spacing: 0) {
            Spacer()
            Kick(same ? d.period.mediumLabel : d.period.shortLabel).frame(width: 68, alignment: .trailing)
            Kick(same ? d.compare.mediumLabel : d.compare.shortLabel).frame(width: 60, alignment: .trailing)
            Kick("Change").frame(width: 54, alignment: .trailing)
        }
        .padding(.top, 10).padding(.bottom, 6)
        Rule()
        ForEach(cats) { c in
            Button { pick = CategoryPick(name: c.name, type: type) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .lastTextBaseline, spacing: 0) {
                        Text(c.name).font(.serif(19)).foregroundColor(Ink.ink).lineLimit(1)
                        Spacer(minLength: 4)
                        cells(c.amount, c.compareAmount, strong: false)
                    }
                    ShareBar(fraction: top > 0 ? c.amount / top : 0).padding(.top, 7)
                    DottedRule().padding(.top, 9)
                }
                .padding(.top, 10).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        Rule().padding(.top, -1)
        HStack(alignment: .lastTextBaseline, spacing: 0) {
            Text("Total").font(.monoSemibold(12)).foregroundColor(Ink.ink)
            Spacer(minLength: 4)
            cells(cats.reduce(0) { $0 + $1.amount }, cats.reduce(0) { $0 + $1.compareAmount }, strong: true)
        }
        .padding(.vertical, 10)
        DoubleRule()
    }

    @ViewBuilder private var pace: some View {
        let slots = max(d.period.dayCount, d.compare.dayCount)
        let projecting = d.period.isCurrent() && d.paceCurrent.count < slots
        let labels = Array(Set([0, slots / 4, slots / 2, slots * 3 / 4, slots - 1])).sorted().map { ($0, String($0 + 1)) }
        SectionHead("Pace", note: "cumulative, by day")
        InkLineChart(main: d.paceCurrent, compare: d.paceCompare, projection: projecting ? d.summary.projectedExpense : nil,
                     projectionLabel: Fmt.chart(d.summary.projectedExpense), slots: slots, stepped: true, xLabels: labels)
            .padding(.top, 12)
        HStack(spacing: 6) {
            Rectangle().fill(Ink.ink).frame(width: 16, height: 2)
            Text(d.period.mediumLabel).font(.mono(10.5)).foregroundColor(Ink.muted).padding(.trailing, 8)
            DottedRule(color: Ink.muted).frame(width: 16)
            Text(d.compare.mediumLabel).font(.mono(10.5)).foregroundColor(Ink.muted).padding(.trailing, 8)
            if projecting {
                Rectangle().fill(Ink.expense).frame(width: 16, height: 2)
                Text("At this pace").font(.mono(10.5)).foregroundColor(Ink.muted)
            }
        }
        .padding(.top, 8)
        if let now = d.paceCurrent.last, d.paceCurrent.count - 1 < d.paceCompare.count, d.paceCompare[d.paceCurrent.count - 1] > 0 {
            let diff = now - d.paceCompare[d.paceCurrent.count - 1]
            let lead: String = d.period.isCurrent() ? "Day \(d.paceCurrent.count): " : "By the end: "
            let gap: String = "\(Fmt.amount(abs(diff))) \(diff >= 0 ? "ahead" : "behind")"
            Prose.join([Prose.plain(lead, size: 19), Prose.figure(gap, size: 19), Prose.plain(" of the same point in \(d.compare.mediumLabel).", size: 19)])
                .padding(.top, 14).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var weekday: some View {
        let peak = d.weekdays.max { $0.average < $1.average }
        SectionHead("By weekday", note: "average per day")
        InkBarChart(bars: d.weekdays.map { InkBar(label: $0.label, value: $0.average, solid: $0.weekday == peak?.weekday) },
                    selected: .constant(nil), height: 132)
            .allowsHitTesting(false).padding(.top, 12)
        if let p = peak, p.average > 0 {
            Prose.join([Prose.figure(p.label, size: 19), Prose.plain(" costs you the most: about ", size: 19),
                        Prose.figure(Fmt.amount(p.average), size: 19), Prose.plain(" each.", size: 19)])
                .padding(.top, 14)
        }
    }

    @ViewBuilder private var notes: some View {
        let list = isExpense ? d.expenseNotes : d.incomeNotes
        if !list.isEmpty {
            SectionHead("Top notes", note: "by total")
            ForEach(Array(list.enumerated()), id: \.element.id) { i, n in
                NameRow(title: n.label, detail: Fmt.entries(n.count), value: Fmt.plain(n.amount), valueColor: Ink.ink, detailColor: Ink.muted, struck: false) {
                    Text(String(i + 1)).font(.serifItalic(30)).foregroundColor(Ink.faint).frame(width: 34, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private var largest: some View {
        let list = isExpense ? d.largestExpenses : d.largestIncome
        if !list.isEmpty {
            SectionHead("Largest entries")
            ForEach(list) { tx in
                Button { nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx) }.buttonStyle(.plain)
            }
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
            Text(flowNote).font(.mono(10.5)).foregroundColor(Ink.muted).padding(.top, 10)
            FlowChart(data: d.flow).padding(.top, 8)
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
        KickRow(left: "Net this period", right: dayLine).padding(.top, 14)
        HeroAmount(text: Fmt.signed(s.net)).padding(.top, 2)
        if c.txCount > 0 {
            let diff = s.net - c.net
            Text(deltaText(diff, nil) + " vs " + d.compare.mediumLabel).font(.monoMedium(12)).foregroundColor(deltaColor(diff, upIsGood: true)).padding(.top, 2)
        }
        stamp(s).padding(.top, 16).padding(.leading, 2)
    }

    private func stamp(_ s: PeriodSummary) -> Stamp {
        guard let rate = s.savingsRate else { return Stamp(text: "No income recorded", color: Ink.expense) }
        return rate >= 0 ? Stamp(text: "Saved " + Fmt.pctPlain(rate) + " of income", color: Ink.income)
                         : Stamp(text: "Overspent by " + Fmt.pctPlain(-rate), color: Ink.expense)
    }

    @ViewBuilder private var statement: some View {
        let s = d.summary
        SectionHead("Income statement", note: d.period.label)
        Group {
            Kick("Income").padding(.top, 12)
            ForEach(d.income) { LedgerRow(label: $0.name, value: Fmt.plain($0.amount)) }
            Rule()
            LedgerRow(label: "Total income", value: Fmt.plain(s.income), strong: true, color: Ink.income)
        }
        Kick("Spending").padding(.top, 14)
        ForEach(d.spending) { LedgerRow(label: $0.name, value: Fmt.plain($0.amount)) }
        Rule()
        LedgerRow(label: "Total spending", value: Fmt.plain(s.expense), strong: true)
        DoubleRule().padding(.top, 8)
        LedgerRow(label: s.net >= 0 ? "Net saved" : "Net overspent", value: Fmt.signedPlain(s.net), strong: true,
                  color: s.net >= 0 ? Ink.income : Ink.expense, large: true)
    }

    @ViewBuilder private var inAndOut: some View {
        let pts = d.cashFlow
        let span: String = "last \(pts.count) \(d.period.noun)s"
        SectionHead("In and out", note: span)
        InkBarChart(bars: pts.enumerated().map { i, p in InkBar(label: p.period.shortLabel, value: p.income, second: p.expense, solid: i == pts.count - 1) },
                    showValues: false, selected: $pairPick)
            .padding(.top, 12)
        HStack(spacing: 6) {
            Rectangle().strokeBorder(Ink.ink, lineWidth: 1).frame(width: 9, height: 9)
            Text("Income").font(.mono(10.5)).foregroundColor(Ink.muted).padding(.trailing, 8)
            Rectangle().fill(Ink.ink).frame(width: 9, height: 9)
            Text("Spending").font(.mono(10.5)).foregroundColor(Ink.muted)
        }
        .padding(.top, 8)
        Text(pairCaption(pts)).font(.mono(10.5)).foregroundColor(Ink.muted).padding(.top, 8)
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
            let picks = n <= 7 ? Array(0..<n) : Array(Set([0, n / 4, n / 2, n * 3 / 4, n - 1])).sorted()
            SectionHead("Balance", note: "all accounts")
            InkLineChart(main: pts.map { $0.balance }, slots: n, xLabels: picks.map { ($0, pts[$0].period.shortLabel) },
                         showScale: false, showDots: n <= 14, endLabel: Fmt.plain(now.balance), height: 156)
                .padding(.top, 12)
            Prose.join([Prose.plain("Now: ", size: 19), Prose.figure(Fmt.amount(now.balance), size: 19), Prose.plain(".", size: 19)]).padding(.top, 12)
        }
    }
}
