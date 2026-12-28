import Foundation

struct PeriodSummary {
    var period: Period
    var income: Double
    var expense: Double
    var txCount: Int
    var expenseCount: Int
    var incomeCount: Int

    var net: Double { income - expense }
    var savingsRate: Double? { income > 0 ? (income - expense) / income : nil }
    var avgExpensePerDay: Double { let d = period.daysElapsed(); return d > 0 ? expense / Double(d) : 0 }
    var avgExpensePerTx: Double { expenseCount > 0 ? expense / Double(expenseCount) : 0 }
    var avgIncomePerTx: Double { incomeCount > 0 ? income / Double(incomeCount) : 0 }
    /// Expected spend if the current daily pace continues.
    var projectedExpense: Double { period.isCurrent() ? avgExpensePerDay * Double(period.dayCount) : expense }
}

struct CategoryStat: Identifiable {
    var name: String
    var emoji: String
    var color: String
    var amount: Double
    var count: Int
    /// 0...1 of the period total for this type
    var share: Double
    /// Same category in the comparison period
    var compareAmount: Double

    var id: String { name }
    var delta: Double { amount - compareAmount }
    var isNew: Bool { compareAmount == 0 && amount > 0 }
}

struct TrendPoint: Identifiable {
    var period: Period
    var income: Double
    var expense: Double
    var id: Period { period }
    var net: Double { income - expense }
}

struct NoteStat: Identifiable {
    var label: String
    var emoji: String = ""
    var color: String = "#94A3B8"
    var amount: Double
    var count: Int
    var id: String { label }
}

struct WeekdayStat: Identifiable {
    var weekday: Int
    var label: String
    var average: Double
    var total: Double
    var id: Int { weekday }
}

struct FlowNode: Identifiable {
    var label: String
    var amount: Double
    /// The category's colour; what was kept is drawn in mint whatever this says.
    var color: String = "#94A3B8"
    var saved = false
    var id: String { label }
}

struct FlowData {
    var sources: [FlowNode]
    var targets: [FlowNode]
    /// When spending exceeds income, the amount covered from savings.
    var deficit: Double
}

struct RecurringItem: Identifiable {
    var name: String
    var emoji: String = ""
    var color: String = "#94A3B8"
    var amount: Double
    var nextDue: Date
    var id: String { name }
}

/// Pure calculations over a list of entries. A straight port of the Android `Analytics` object.
enum Analytics {

    static func inPeriod(_ txs: [Tx], _ p: Period) -> [Tx] {
        let s = p.start, e = p.endExclusive
        return txs.filter { $0.date >= s && $0.date < e }
    }

    static func summary(_ txs: [Tx], _ p: Period) -> PeriodSummary {
        let inP = inPeriod(txs, p)
        let inc = inP.filter { $0.type == .income }, exp = inP.filter { $0.type == .expense }
        return PeriodSummary(period: p, income: inc.reduce(0) { $0 + $1.amount }, expense: exp.reduce(0) { $0 + $1.amount },
                             txCount: inP.count, expenseCount: exp.count, incomeCount: inc.count)
    }

    static func categories(_ txs: [Tx], _ p: Period, _ type: TxType, compare: Period? = nil) -> [CategoryStat] {
        let cur = inPeriod(txs, p).filter { $0.type == type }
        let cmp = compare.map { inPeriod(txs, $0).filter { $0.type == type } } ?? []
        let total = cur.reduce(0) { $0 + $1.amount }
        var cmpByName: [String: Double] = [:]
        cmp.forEach { cmpByName[$0.categoryName, default: 0] += $0.amount }
        return Dictionary(grouping: cur, by: { $0.categoryName }).map { name, items in
            let amount = items.reduce(0) { $0 + $1.amount }
            let newest = items.max { $0.date < $1.date }!
            return CategoryStat(name: name, emoji: newest.categoryEmoji, color: newest.categoryColor, amount: amount, count: items.count,
                                share: total > 0 ? amount / total : 0, compareAmount: cmpByName[name] ?? 0)
        }.sorted { ($0.amount, $1.name) > ($1.amount, $0.name) }
    }

    /// Last `count` periods ending at `p` (inclusive), oldest first.
    static func trend(_ txs: [Tx], _ p: Period, count: Int) -> [TrendPoint] {
        (0..<count).reversed().map { back in
            let per = p.shift(-back); let s = summary(txs, per)
            return TrendPoint(period: per, income: s.income, expense: s.expense)
        }
    }

    /// Average per period over the `count` periods before `p` (excluding `p` and empty periods).
    static func averageBefore(_ txs: [Tx], _ p: Period, _ type: TxType, count: Int) -> Double? {
        let pts = (1...count).map { summary(txs, p.shift(-$0)) }.filter { $0.txCount > 0 }
        if pts.isEmpty { return nil }
        return pts.reduce(0) { $0 + (type == .expense ? $1.expense : $1.income) } / Double(pts.count)
    }

    /// Total of `type` on each day of the period; one entry per day, zero where nothing happened.
    static func perDay(_ txs: [Tx], _ p: Period, _ type: TxType) -> [Double] {
        var out = [Double](repeating: 0, count: max(p.dayCount, 0))
        inPeriod(txs, p).filter { $0.type == type }.forEach { out[p.dayIndex(of: $0.date)] += $0.amount }
        return out
    }

    /// Running total by day. For the current period the list stops at today.
    static func cumulativeByDay(_ txs: [Tx], _ p: Period, _ type: TxType, clampToToday: Bool) -> [Double] {
        let days = clampToToday ? p.daysElapsed() : p.dayCount
        if days <= 0 { return [] }
        let per = perDay(txs, p, type)
        var run = 0.0
        return (0..<days).map { run += per[$0]; return run }
    }

    static func byWeekday(_ txs: [Tx], _ p: Period, _ type: TxType) -> [WeekdayStat] {
        let cal = Calendar.current
        var totals = [Double](repeating: 0, count: 8)
        inPeriod(txs, p).filter { $0.type == type }.forEach { totals[cal.component(.weekday, from: $0.date)] += $0.amount }
        // How often each weekday has occurred in the elapsed part of the period
        var occurrences = [Int](repeating: 0, count: 8)
        var d = p.start
        for _ in 0..<p.daysElapsed() {
            occurrences[cal.component(.weekday, from: d)] += 1
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        let labels = ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        return (0..<7).map { ((cal.firstWeekday - 1 + $0) % 7) + 1 }.map { w in
            WeekdayStat(weekday: w, label: labels[w], average: occurrences[w] > 0 ? totals[w] / Double(occurrences[w]) : 0, total: totals[w])
        }
    }

    static func topNotes(_ txs: [Tx], _ p: Period, _ type: TxType, limit: Int = 5) -> [NoteStat] {
        let withNotes = inPeriod(txs, p).filter { $0.type == type && !$0.note.trimmingCharacters(in: .whitespaces).isEmpty }
        return Dictionary(grouping: withNotes, by: { $0.note.trimmingCharacters(in: .whitespaces).lowercased() }).map { _, items in
            let newest = items.max { $0.date < $1.date }!
            return NoteStat(label: newest.note.trimmingCharacters(in: .whitespaces), emoji: newest.categoryEmoji, color: newest.categoryColor,
                            amount: items.reduce(0) { $0 + $1.amount }, count: items.count)
        }.sorted { ($0.amount, $1.label) > ($1.amount, $0.label) }.prefix(limit).map { $0 }
    }

    static func largest(_ txs: [Tx], _ p: Period, _ type: TxType, limit: Int = 5) -> [Tx] {
        Array(inPeriod(txs, p).filter { $0.type == type }.sorted { $0.amount > $1.amount }.prefix(limit))
    }

    static func flow(_ txs: [Tx], _ p: Period) -> FlowData {
        let inP = inPeriod(txs, p)
        func nodes(_ type: TxType) -> [FlowNode] {
            Dictionary(grouping: inP.filter { $0.type == type }, by: { $0.categoryName })
                .map { FlowNode(label: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }, color: $0.value.first?.categoryColor ?? "#94A3B8") }
                .sorted { ($0.amount, $1.label) > ($1.amount, $0.label) }
        }
        let sources = nodes(.income); var targets = nodes(.expense)
        let income = sources.reduce(0) { $0 + $1.amount }, expense = targets.reduce(0) { $0 + $1.amount }
        var deficit = 0.0
        if income > expense && income > 0 { targets.append(FlowNode(label: "Saved", amount: income - expense, saved: true)) }
        else if expense > income { deficit = expense - income }
        return FlowData(sources: sources, targets: targets, deficit: deficit)
    }

    /// Cumulative net balance at the end of every month from the first entry to the last, oldest first.
    static func balanceOverTime(_ txs: [Tx]) -> [(period: Period, balance: Double)] {
        guard let first = txs.map({ $0.date }).min(), let last = txs.map({ $0.date }).max() else { return [] }
        var cur = Period.of(.month, first); let end = Period.of(.month, last)
        var out: [(period: Period, balance: Double)] = []; var run = 0.0
        while cur.start <= end.start {
            run += summary(txs, cur).net
            out.append((cur, run))
            cur = cur.next
        }
        return out
    }

    /// Payments with the same category and note seen in three or more months and still active.
    static func recurring(_ txs: [Tx], limit: Int = 6, now: Date = Date()) -> [RecurringItem] {
        let cal = Calendar.current
        let activeSince = now.addingTimeInterval(-75 * 86_400)
        func ym(_ d: Date) -> Int { let c = cal.dateComponents([.year, .month], from: d); return c.year! * 12 + c.month! }
        let groups = Dictionary(grouping: txs.filter { $0.type == .expense }, by: { $0.categoryName + "|" + $0.note.trimmingCharacters(in: .whitespaces).lowercased() })
        return groups.values.compactMap { items -> RecurringItem? in
            if Set(items.map { ym($0.date) }).count < 3 { return nil }
            let last = items.max { $0.date < $1.date }!
            if last.date < activeSince { return nil }
            return RecurringItem(name: last.title, emoji: last.categoryEmoji, color: last.categoryColor,
                                 amount: median(items.map { $0.amount }), nextDue: cal.date(byAdding: .month, value: 1, to: last.date)!)
        }.sorted { ($0.amount, $1.name) > ($1.amount, $0.name) }.prefix(limit).map { $0 }
    }

    static func median(_ values: [Double]) -> Double {
        if values.isEmpty { return 0 }
        let s = values.sorted(); let m = s.count / 2
        return s.count % 2 == 1 ? s[m] : (s[m - 1] + s[m]) / 2
    }

    static func pctChange(_ current: Double, _ previous: Double) -> Double? {
        previous > 0 ? (current - previous) / previous : nil
    }
}
