import SwiftUI

/// Home: the month as a ring. The middle says what is left; each segment is a category's share of income,
/// so the empty part of the ring is the money not spent. Under it: money in and out, where the month is
/// heading, and what is coming up.
struct HomeView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @State private var period = Period.currentMonth
    @State private var picked: Int?

    var body: some View {
        let txs = store.txs
        let s = Analytics.summary(txs, period)
        let prev = Analytics.summary(txs, period.previous)
        let cats = Analytics.categories(txs, period, .expense, compare: period.previous)
        let daily = Analytics.perDay(txs, period, .expense)
        let recurring = Analytics.recurring(txs, limit: 5)
        let upcoming = Array(store.planned.filter { !$0.isDone && Fmt.daysUntil($0.date) <= 30 }.sorted { $0.date < $1.date }.prefix(5))
        Page {
            header
            ring(s, cats)
            chips(cats)
            inAndOut(s)
            if s.expense > 0 { forecast(s, prev, daily) }
            balance
            if txs.isEmpty {
                empty
            } else {
                upcomingList(upcoming)
                if !recurring.isEmpty { recurringList(recurring) }
                recent(Array(store.sorted.prefix(5)))
            }
        }
        .onChange(of: period) { _ in picked = nil }
    }

    // MARK: Header

    private var header: some View {
        ScreenHeader(kicker: Fmt.greeting(), title: period.label) {
            HStack(spacing: 0) {
                PillIcon(systemName: "chevron.left", label: "Previous month") { period = period.previous }
                PillIcon(systemName: "chevron.right", label: "Next month", dim: period.next.start > Date()) { period = period.next }
                PillIcon(systemName: "gearshape", label: "Settings") { nav.showSettings = true }
            }
            .padding(.horizontal, 2)
            .glassCapsule()
        }
    }

    // MARK: The ring

    @ViewBuilder private func ring(_ s: PeriodSummary, _ cats: [CategoryStat]) -> some View {
        // Every category as a share of income. Without income it is a share of spending.
        let whole: Double = max(s.income, s.expense)
        let segments: [RingSegment] = cats.map { RingSegment(value: $0.amount, color: Color(hexString: $0.color)) }
        let chosen: CategoryStat? = picked.flatMap { $0 < cats.count ? cats[$0] : nil }
        ZStack {
            RingChart(segments: segments, total: whole, selected: $picked)
            Button { picked = nil } label: { center(s, chosen) }.buttonStyle(.plain)
        }
        .frame(width: 288, height: 288)
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .accessibilityElement(children: .contain)
    }

    /// The middle of the ring: what is left, or the category whose segment is selected.
    @ViewBuilder private func center(_ s: PeriodSummary, _ c: CategoryStat?) -> some View {
        VStack(spacing: 4) {
            if let c = c {
                Text(c.emoji).font(.system(size: 26))
                Overline(c.name)
                HeroAmount(text: Fmt.amount(c.amount))
                Pill(Fmt.pctPlain(c.share) + " of spending")
            } else {
                Overline(centerLabel(s))
                HeroAmount(text: Fmt.signed(s.net))
                if s.txCount > 0 {
                    Pill(s.income > 0 ? Fmt.pctPlain(s.expense / s.income) + " of income spent" : "No income yet")
                }
            }
        }
        .frame(width: 196, height: 196)
        .contentShape(Circle())
    }

    private func centerLabel(_ s: PeriodSummary) -> String {
        if !period.isCurrent() { return "Net in " + period.headline }
        return s.net >= 0 ? "Left this month" : "Over this month"
    }

    /// One chip per category, in a row that scrolls out past the margins.
    private func chips(_ cats: [CategoryStat]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(cats.enumerated()), id: \.element.id) { i, c in
                    Button { picked = (picked == i) ? nil : i } label: {
                        HStack(spacing: 7) {
                            Circle().fill(Color(hexString: c.color)).frame(width: 8, height: 8)
                            Text(shortName(c.name)).font(.outfit(13)).foregroundColor(Aura.text)
                            Text(Fmt.pctPlain(c.share)).font(.outfitMedium(13)).foregroundColor(Aura.secondary)
                        }
                        .padding(.horizontal, 12).frame(height: 34)
                        .glassCapsule(strong: picked == i)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Metrics.margin + 4)
        }
        .padding(.horizontal, -Metrics.margin)
        .padding(.top, 8)
    }

    /// "Housing & Rent" -> "Housing"
    private func shortName(_ name: String) -> String {
        guard let r = name.range(of: " &") else { return name }
        return String(name[..<r.lowerBound])
    }

    // MARK: Cards

    private func inAndOut(_ s: PeriodSummary) -> some View {
        HStack(spacing: 10) {
            statCard("Income", "arrow.down.left", Aura.income, Aura.income, s.income)
            statCard("Spent", "arrow.up.right", Aura.expense, Aura.expenseInk, s.expense)
        }
        .padding(.top, 14)
    }

    private func statCard(_ label: String, _ icon: String, _ tint: Color, _ ink: Color, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold)).foregroundColor(ink)
                    .frame(width: 26, height: 26).background(Circle().fill(tint.opacity(0.15)))
                Text(label).font(.outfit(13)).foregroundColor(Aura.secondary)
            }
            SplitAmount(text: Fmt.amount(value), size: 24)
        }
        .card()
    }

    /// Where the month is heading: the running total so far, and a dotted line to where it ends at this pace.
    @ViewBuilder private func forecast(_ s: PeriodSummary, _ prev: PeriodSummary, _ daily: [Double]) -> some View {
        let current = period.isCurrent()
        let elapsed = min(max(period.daysElapsed(), 1), period.dayCount)
        let running: [Double] = runningTotal(Array(daily.prefix(elapsed)))
        let headline: String = current ? "On pace for " + Fmt.amount(s.projectedExpense) : Fmt.amount(s.avgExpensePerDay) + " a day"
        let short = period.shortLabel
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(current ? "Forecast" : "Spending").font(.outfit(13)).foregroundColor(Aura.secondary)
                    Text(headline).font(.outfit(21)).tracking(-0.2).foregroundColor(Aura.text).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 8)
                if let pct = Analytics.pctChange(s.expense, prev.expense), pct != 0 {
                    Pill.verdict(Fmt.pct(pct) + " vs " + period.previous.shortLabel, good: pct < 0)
                }
            }
            LineChart(main: running, projection: (current && elapsed < period.dayCount) ? s.projectedExpense : nil,
                      slots: period.dayCount, stepped: true, bare: true, warm: true, height: 74)
                .padding(.top, 6)
            HStack {
                Text("1 " + short).font(.outfit(11)).foregroundColor(Aura.muted)
                Spacer()
                if current { Text("today").font(.outfit(11)).foregroundColor(Aura.muted) }
                Spacer()
                Text(String(period.dayCount) + " " + short).font(.outfit(11)).foregroundColor(Aura.muted)
            }
        }
        .padding(.bottom, -4)
        .card()
        .padding(.top, 10)
    }

    private func runningTotal(_ values: [Double]) -> [Double] {
        var sum = 0.0
        return values.map { (v: Double) -> Double in sum += v; return sum }
    }

    private var balance: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Total balance").font(.outfit(13)).foregroundColor(Aura.secondary)
                Text("all accounts").font(.outfit(11)).foregroundColor(Aura.muted)
            }
            Spacer(minLength: 8)
            SplitAmount(text: Fmt.amount(store.balance), size: 20)
        }
        .card(padding: 14)
        .padding(.top, 10)
    }

    // MARK: Lists

    @ViewBuilder private func upcomingList(_ items: [Planned]) -> some View {
        SectionHead(title: "Upcoming") { Button { nav.tab = 3 } label: { LinkLabel("Planned") }.buttonStyle(.plain) }
        if items.isEmpty {
            Text("Nothing planned in the next 30 days").font(.outfit(14)).foregroundColor(Aura.muted).card()
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, p in
                    let overdue = Fmt.daysUntil(p.date) < 0
                    let detail: String = Fmt.dateShort(p.date) + " · " + Fmt.due(p.date).lowercased()
                    NameRow(title: p.title, detail: detail, value: Fmt.entry(p.amount, income: p.type == .income),
                            valueColor: p.type == .income ? Aura.income : Aura.text, detailColor: overdue ? Aura.expenseInk : Aura.muted,
                            struck: false, divider: i < items.count - 1) {
                        EmojiTile(emoji: p.categoryEmoji)
                    }
                }
            }
            .listCard()
        }
    }

    @ViewBuilder private func recurringList(_ items: [RecurringItem]) -> some View {
        SectionHead("Recurring", note: "about monthly")
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, r in
                NameRow(title: r.name, detail: "next " + Fmt.dateShort(r.nextDue), value: "≈ " + Fmt.amount(r.amount),
                        valueColor: Aura.text, detailColor: Aura.muted, struck: false, divider: i < items.count - 1) {
                    EmojiTile(emoji: r.emoji, color: r.color)
                }
            }
        }
        .listCard()
    }

    @ViewBuilder private func recent(_ items: [Tx]) -> some View {
        SectionHead(title: "Recent") { Button { nav.tab = 1 } label: { LinkLabel("See all") }.buttonStyle(.plain) }
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, tx in
                Button { nav.entry = EntryTarget(tx: tx) } label: { EntryRow(tx: tx, divider: i < items.count - 1) }.buttonStyle(.plain)
            }
        }
        .listCard()
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Nothing recorded yet.").font(.outfitMedium(17)).foregroundColor(Aura.text)
            Text("Tap + to write down the first one.").font(.outfit(14)).foregroundColor(Aura.muted)
        }
        .card()
        .padding(.top, 22)
    }
}
