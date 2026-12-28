import Foundation

/// Number and date formatting. Figures use German conventions (1.234,56 €) like the Android app;
/// words (month names) are English to match the interface.
enum Fmt {
    static let wordsLocale = Locale(identifier: "en_GB")
    private static let figures = Locale(identifier: "de_DE")

    private static let plainF: NumberFormatter = {
        let f = NumberFormatter(); f.locale = figures; f.numberStyle = .decimal
        f.minimumFractionDigits = 2; f.maximumFractionDigits = 2; return f
    }()
    private static let wholeF: NumberFormatter = {
        let f = NumberFormatter(); f.locale = figures; f.numberStyle = .decimal
        f.maximumFractionDigits = 0; return f
    }()
    private static let oneF: NumberFormatter = {
        let f = NumberFormatter(); f.locale = figures; f.numberStyle = .decimal
        f.minimumFractionDigits = 1; f.maximumFractionDigits = 1; return f
    }()

    static let currency = "€"

    /// "1.234,56": a figure in a ledger or table column, where the currency is understood.
    static func plain(_ v: Double) -> String { plainF.string(from: NSNumber(value: v)) ?? "0,00" }
    /// "1.234,56 €"
    static func amount(_ v: Double) -> String { plain(v) + " " + currency }
    /// "+1.234,56 €" / "−1.234,56 €"
    static func signed(_ v: Double) -> String { (v >= 0 ? "+" : "−") + amount(abs(v)) }
    static func signedPlain(_ v: Double) -> String { (v >= 0 ? "+" : "−") + plain(abs(v)) }
    /// "+12,00 €" / "−12,00 €", with the sign taken from the kind of entry rather than the number.
    static func entry(_ v: Double, income: Bool) -> String { (income ? "+" : "−") + amount(abs(v)) }
    /// "Good morning", by the clock.
    static func greeting(_ now: Date = Date()) -> String {
        let h = Calendar.current.component(.hour, from: now)
        if h < 5 { return "Good night" }
        if h < 12 { return "Good morning" }
        if h < 18 { return "Good afternoon" }
        return "Good evening"
    }
    /// "+12%" / "−8%"
    static func pct(_ fraction: Double) -> String { (fraction >= 0 ? "+" : "−") + "\(Int((abs(fraction) * 100).rounded()))%" }
    static func pctPlain(_ fraction: Double) -> String { "\(Int((fraction * 100).rounded()))%" }
    /// "1.517", "12,3k": a figure printed on a chart.
    static func chart(_ v: Double) -> String {
        if abs(v) >= 1_000_000 { return (oneF.string(from: NSNumber(value: v / 1_000_000)) ?? "") + "M" }
        if abs(v) >= 10_000 { return (oneF.string(from: NSNumber(value: v / 1_000)) ?? "") + "k" }
        return wholeF.string(from: NSNumber(value: v)) ?? "0"
    }

    private static func df(_ pattern: String) -> DateFormatter {
        let f = DateFormatter(); f.locale = wordsLocale; f.dateFormat = pattern; return f
    }
    private static let dShort = df("d MMM"), dFull = df("d MMM yyyy"), dWeek = df("EEE d MMM"), dDay = df("d"), dMon = df("MMM")

    static func dateShort(_ d: Date) -> String { dShort.string(from: d) }
    static func date(_ d: Date) -> String { dFull.string(from: d) }
    static func day(_ d: Date) -> String { dDay.string(from: d) }
    static func month(_ d: Date) -> String { dMon.string(from: d) }

    /// "Today", "Yesterday", or "Mon 3 Jun"
    static func relativeDay(_ d: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "Today" }
        if cal.isDateInYesterday(d) { return "Yesterday" }
        return cal.isDate(d, equalTo: Date(), toGranularity: .year) ? dWeek.string(from: d) : dFull.string(from: d)
    }

    /// Whole days from today to `d` (negative when overdue).
    static func daysUntil(_ d: Date) -> Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day ?? 0
    }

    static func due(_ d: Date) -> String {
        let n = daysUntil(d)
        if n < 0 { return "Overdue" }
        if n == 0 { return "Due today" }
        if n == 1 { return "Tomorrow" }
        return "In \(n) days"
    }

    static func entries(_ n: Int) -> String { n == 1 ? "1 entry" : "\(n) entries" }

    /// Parses what someone types into an amount field: "12,50", "12.50", "1.234,56".
    static func parseAmount(_ s: String) -> Double? {
        var c = s.filter { "0123456789.,-".contains($0) }
        if c.isEmpty { return nil }
        if c.contains(",") && c.contains(".") {
            // The later separator is the decimal one.
            if let lc = c.lastIndex(of: ","), let ld = c.lastIndex(of: "."), lc > ld {
                c = c.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                c = c.replacingOccurrences(of: ",", with: "")
            }
        } else if c.contains(",") {
            c = c.replacingOccurrences(of: ",", with: ".")
        }
        return Double(c).map { abs($0) }
    }
}
