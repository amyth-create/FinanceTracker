import SwiftUI

/// Home: the month as a statement. One figure, the ledger behind it, a bar per day, and what the app noticed.
struct HomeView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @State private var period = Period.currentMonth
    @State private var pickedDay: Int?

    var body: some View {
        let txs = store.txs
        let s = Analytics.summary(txs, period)
        let prev = Analytics.summary(txs, period.previous)
        let cats = Analytics.categories(txs, period, .expense, compare: period.previous)
        let daily = Analytics.perDay(txs, period, .expense)
        let recurring = Analytics.recurring(txs, limit: 5)
        let upcoming = store.planned.filter { !$0.isDone && Fmt.daysUntil($0.date) <= 30 }.sorted { $0.date < $1.date }.prefix(5)

        Page {
            MastheadBar {
                Button { nav.showSettings = true } label: {
                    Image(systemName: "gearshape").font(.system(size: 18)).foregroundColor(Ink.ink).frame(width: 40, height: 40)
                }
                .buttonStyle(.plain).accessibilityLabel("Settings")
            }
            PeriodMasthead(period: $period)
            DoubleRule().padding(.top, 10)

            figure(s)
            strip(daily)

            if txs.isEmpty {
                empty
            } else {
                prose(s, prev).lineSpacing(2).padding(.top, 22).fixedSize(horizontal: false, vertical: true)
                if !cats.isEmpty { categories(cats) }
                comingUp(Array(upcoming))
                if !recurring.isEmpty { recurringList(recurring) }
                latest(Array(store.sorted.prefix(5)))
            }
            EndMark()
        }
        .overlay(alignment: .bottomTrailing) { FabPill(title: "Entry") { nav.entry = EntryTarget(tx: nil) } }
        .onChange(of: period) { _ in pickedDay = nil }
    }

    // MARK: The figure and its ledger

    @ViewBuilder private func figure(_ s: PeriodSummary) -> some View {
        let dayLine: String = period.isCurrent() ? "Day \(period.daysElapsed()) of \(period.dayCount)" : "\(period.dayCount) days"
        KickRow(left: "Net this period", right: dayLine).padding(.top, 14)
        HeroAmount(text: Fmt.signed(s.net)).padding(.top, 2)
        Rule().padding(.top, 6)
        LedgerRow(label: "Income", value: Fmt.plain(s.income), color: Ink.income)
        LedgerRow(label: "Spent", value: Fmt.plain(s.expense))
        Rule()
        LedgerRow(label: "Net", value: Fmt.signedPlain(s.net), strong: true)
        LedgerRow(label: "Total balance", value: Fmt.plain(store.balance))
    }

    // MARK: One bar per day

    @ViewBuilder private func strip(_ daily: [Double]) -> some View {
        let short = period.shortLabel
        let range: String = "1 – \(period.dayCount) \(short)"
        KickRow(left: "Spent per day", right: range).padding(.top, 20)
        DayStrip(amounts: daily, elapsed: period.daysElapsed(), today: period.isCurrent() ? period.daysElapsed() - 1 : nil, selected: $pickedDay)
            .padding(.top, 8)
        HStack {
            Text(stripCaption(daily, short)).font(.mono(10.5)).foregroundColor(Ink.muted)
            Spacer()
            Text(stripAmount(daily)).font(.mono(10.5)).foregroundColor(Ink.muted)
        }
        .padding(.top, 4)
    }

    private func stripCaption(_ daily: [Double], _ short: String) -> String {
        guard let i = pickedDay, i < daily.count else { return "Tap a day" }
        let what = i >= period.daysElapsed() ? "not yet" : (daily[i] > 0 ? "spent" : "nothing spent")
        return "\(i + 1) \(short) · \(what)"
    }

    private func stripAmount(_ daily: [Double]) -> String {
        guard let i = pickedDay, i < daily.count else { return period.isCurrent() ? "▲ today" : "" }
        return daily[i] > 0 ? Fmt.amount(daily[i]) : "—"
    }

    // MARK: What the app noticed, as a sentence

    private func prose(_ s: PeriodSummary, _ prev: PeriodSummary) -> Text {
        let month = period.headline
        if s.txCount == 0 { return Prose.plain("Nothing recorded in " + month + " yet.") }
        if s.expense <= 0 {
            return Prose.join([Prose.plain("Nothing spent in \(month) so far, and "), Prose.figure(Fmt.amount(s.income)), Prose.plain(" in.")])
        }
        var parts: [Text] = []
        if period.isCurrent() {
            parts.append(Prose.plain("You are spending about "))
            parts.append(Prose.figure(Fmt.amount(s.avgExpensePerDay)))
            parts.append(Prose.plain(" a day. At this pace \(month) closes at "))
            parts.append(Prose.figure(Fmt.amount(s.projectedExpense)))
        } else {
            parts.append(Prose.plain("You spent about "))
            parts.append(Prose.figure(Fmt.amount(s.avgExpensePerDay)))
            parts.append(Prose.plain(" a day in \(month), "))
            parts.append(Prose.figure(Fmt.amount(s.expense)))
            parts.append(Prose.plain(" in all"))
        }
        if let pct = Analytics.pctChange(s.expense, prev.expense), pct != 0 {
            let direction = pct > 0 ? "above" : "below"
            parts.append(Prose.plain(", "))
            parts.append(Prose.flag("\(Fmt.pctPlain(abs(pct))) \(direction)", good: pct < 0))
            parts.append(Prose.plain(" \(period.previous.headline)"))
        }
        parts.append(Prose.plain("."))
        return Prose.join(parts)
    }

    // MARK: Sections

    @ViewBuilder private func categories(_ cats: [CategoryStat]) -> some View {
        let shown = Array(cats.prefix(5)), rest = Array(cats.dropFirst(5))
        let top = shown.first?.amount ?? 0
        SectionHead(title: "Where it went") { Button { nav.tab = 2 } label: { LinkLabel("Reports →") }.buttonStyle(.plain) }
        ForEach(shown) { c in
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .lastTextBaseline) {
                    Text(c.name).font(.serif(20)).foregroundColor(Ink.ink).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(Fmt.pctPlain(c.share)).font(.mono(11)).foregroundColor(Ink.muted)
                    Text(Fmt.plain(c.amount)).font(.monoMedium(13)).foregroundColor(Ink.ink).frame(width: 86, alignment: .trailing)
                }
                ShareBar(fraction: top > 0 ? c.amount / top : 0).padding(.top, 7)
                DottedRule().padding(.top, 9)
            }
            .padding(.top, 10)
        }
        if !rest.isEmpty {
            let more: String = "+ \(rest.count) more · \(Fmt.plain(rest.reduce(0) { $0 + $1.amount }))"
            Text(more).font(.mono(11)).foregroundColor(Ink.muted).padding(.vertical, 10)
        }
    }

    @ViewBuilder private func comingUp(_ items: [Planned]) -> some View {
        SectionHead(title: "Coming up") { Button { nav.tab = 3 } label: { LinkLabel("Planned →") }.buttonStyle(.plain) }
        if items.isEmpty {
            Text("Nothing planned in the next 30 days").font(.mono(11)).foregroundColor(Ink.muted).padding(.vertical, 12)
        }
        ForEach(items) { p in
            let overdue = Fmt.daysUntil(p.date) < 0
            NameRow(title: p.title, detail: Fmt.due(p.date), value: (p.type == .income ? "+" : "−") + Fmt.plain(p.amount),
                    valueColor: p.type == .income ? Ink.income : Ink.ink, detailColor: overdue ? Ink.expense : Ink.muted, struck: false) {
                DateBox(date: p.date).padding(.trailing, 14)
            }
        }
    }

    @ViewBuilder private func recurringList(_ items: [RecurringItem]) -> some View {
        SectionHead("Recurring", note: "about monthly")
        ForEach(items) { r in
            NameRow(title: r.name, detail: "next " + Fmt.dateShort(r.nextDue), value: "≈ " + Fmt.plain(r.amount))
        }
    }

    @ViewBuilder private func latest(_ items: [Tx]) -> some View {
        SectionHead(title: "Latest entries") { Button { nav.tab = 1 } label: { LinkLabel("All →") }.buttonStyle(.plain) }
        ForEach(items) { tx in
            Button { nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx) }.buttonStyle(.plain)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 8) {
            Prose.plain("Nothing recorded yet.")
            Text("Tap Entry to write down the first one.").font(.mono(11)).foregroundColor(Ink.muted)
        }
        .padding(.vertical, 36)
    }
}
