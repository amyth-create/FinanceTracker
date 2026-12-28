import Foundation

enum Granularity: Int, Codable, CaseIterable {
    case month, quarter, year
    var noun: String { switch self { case .month: return "month"; case .quarter: return "quarter"; case .year: return "year" } }
}

enum CompareMode { case previous, lastYear }

/// A reporting period: a calendar month, quarter or year in the device's time zone.
/// `month` is 0-based; for a quarter it is the first month of the quarter.
struct Period: Hashable {
    var granularity: Granularity
    var year: Int
    var month: Int = 0

    private static var cal: Calendar { Calendar.current }
    private var span: Int { switch granularity { case .month: return 1; case .quarter: return 3; case .year: return 12 } }

    var start: Date { Period.cal.date(from: DateComponents(year: year, month: month + 1, day: 1))! }
    /// First instant after the period.
    var endExclusive: Date { Period.cal.date(byAdding: .month, value: span, to: start)! }

    func contains(_ d: Date) -> Bool { d >= start && d < endExclusive }

    var dayCount: Int { Period.cal.dateComponents([.day], from: start, to: endExclusive).day ?? 0 }

    /// 0-based day index of a date inside this period, clamped to the period.
    func dayIndex(of d: Date) -> Int {
        let n = Period.cal.dateComponents([.day], from: start, to: Period.cal.startOfDay(for: d)).day ?? 0
        return min(max(n, 0), dayCount - 1)
    }

    /// Days elapsed so far if the period contains now, else the full count (0 if it is in the future).
    func daysElapsed(now: Date = Date()) -> Int {
        if now < start { return 0 }
        if now >= endExclusive { return dayCount }
        return dayIndex(of: now) + 1
    }

    func isCurrent(now: Date = Date()) -> Bool { contains(now) }

    func shift(_ steps: Int) -> Period {
        let d = Period.cal.date(byAdding: .month, value: steps * span, to: start)!
        let c = Period.cal.dateComponents([.year, .month], from: d)
        return Period(granularity: granularity, year: c.year!, month: c.month! - 1)
    }

    var previous: Period { shift(-1) }
    var next: Period { shift(1) }
    var lastYear: Period { Period(granularity: granularity, year: year - 1, month: month) }
    func compareTarget(_ mode: CompareMode) -> Period { mode == .previous ? previous : lastYear }

    private func fmt(_ pattern: String) -> String {
        let f = DateFormatter(); f.locale = Fmt.wordsLocale; f.dateFormat = pattern
        return f.string(from: start)
    }
    private var quarter: String { "Q\(month / 3 + 1)" }

    /// "September 2026", "Q3 2026", "2026"
    var label: String {
        switch granularity { case .month: return fmt("MMMM yyyy"); case .quarter: return "\(quarter) \(year)"; case .year: return "\(year)" }
    }
    /// "Sep", "Q3", "2026": for axis labels
    var shortLabel: String {
        switch granularity { case .month: return fmt("MMM"); case .quarter: return quarter; case .year: return "\(year)" }
    }
    /// "Sep 26", "Q3 26", "2026"
    var mediumLabel: String {
        switch granularity { case .month: return fmt("MMM yy"); case .quarter: return "\(quarter) \(year % 100)"; case .year: return "\(year)" }
    }
    /// "September", "Q3", "2026": the masthead
    var headline: String {
        switch granularity { case .month: return fmt("MMMM"); case .quarter: return quarter; case .year: return "\(year)" }
    }
    var noun: String { granularity.noun }

    func with(_ g: Granularity) -> Period { Period.of(g, start) }

    static func of(_ g: Granularity, _ d: Date) -> Period {
        let c = cal.dateComponents([.year, .month], from: d)
        let m = c.month! - 1
        switch g {
        case .month: return Period(granularity: g, year: c.year!, month: m)
        case .quarter: return Period(granularity: g, year: c.year!, month: (m / 3) * 3)
        case .year: return Period(granularity: g, year: c.year!, month: 0)
        }
    }

    static var currentMonth: Period { of(.month, Date()) }
}
