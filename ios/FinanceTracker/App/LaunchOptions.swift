import Foundation

/// Launch arguments used to take screenshots (`xcrun simctl launch … -uiSeed YES -uiScreen reports`).
/// With none given, the app behaves normally. UserDefaults reads `-key value` arguments by itself.
enum LaunchOptions {
    private static var d: UserDefaults { .standard }
    /// Start from sample data in a separate file, leaving real data untouched.
    static var seed: Bool { d.bool(forKey: "uiSeed") }
    /// home, activity, reports, planned, entry, settings
    static var screen: String { d.string(forKey: "uiScreen") ?? "home" }
    /// Reports tab: 0 spending, 1 income, 2 cash flow
    static var reportTab: Int { d.integer(forKey: "uiTab") }
    /// Title of the section to scroll to.
    static var anchor: String? { d.string(forKey: "uiAnchor") }
}

/// Six months of plausible entries, the same shape as the Android screenshot test uses.
enum SampleData {
    static func entries(now: Date = Date()) -> [Tx] {
        let cal = Calendar.current
        func cat(_ name: String, _ type: TxType) -> Category {
            (type == .expense ? Defaults.expense : Defaults.income).first { $0.name == name } ?? Category(name: name, emoji: "📦", color: "#94A3B8", type: type)
        }
        var out: [Tx] = []
        func add(_ monthsAgo: Int, _ day: Int, _ type: TxType, _ amount: Double, _ category: String, _ note: String) {
            guard let month = cal.date(byAdding: .month, value: -monthsAgo, to: now) else { return }
            var c = cal.dateComponents([.year, .month], from: month)
            let days = cal.range(of: .day, in: .month, for: month)?.count ?? 28
            c.day = min(day, days); c.hour = 12
            guard let date = cal.date(from: c), date <= now else { return }
            let k = cat(category, type)
            out.append(Tx(type: type, amount: (amount * 100).rounded() / 100, categoryName: k.name, categoryEmoji: k.emoji, categoryColor: k.color, note: note, date: date))
        }
        for m in (0...5).reversed() {
            let k = 1.0 + Double(5 - m) * 0.07
            add(m, 1, .income, 2840, "Salary", "Monthly salary")
            add(m, 2, .expense, 940, "Housing & Rent", "Rent")
            add(m, 3, .expense, 61.37 * k, "Groceries", "Weekly shop")
            add(m, 5, .expense, 23.9 * k, "Food & Drink", "Lunch")
            add(m, 6, .expense, 12.99, "Subscriptions", "Music")
            add(m, 8, .expense, 48.2 * k, "Transport", "Monthly pass")
            add(m, 10, .expense, 74.15 * k, "Groceries", "Weekly shop")
            add(m, 12, .expense, 36.4 * k, "Food & Drink", "Dinner out")
            if m % 2 == 0 { add(m, 14, .expense, 129, "Shopping", "Shoes") }
            if m == 0 || m == 3 { add(m, 15, .income, 310.5, "Freelance", "Logo work") }
            add(m, 17, .expense, 58.6 * k, "Utilities", "Electricity")
            add(m, 20, .expense, 19.5 * k, "Entertainment", "Cinema")
        }
        return out
    }

    static func planned(now: Date = Date()) -> [Planned] {
        let other = Defaults.expense.first { $0.name == "Other" } ?? Defaults.expense[0]
        return [("Car insurance", 48.20, 3), ("Gym membership", 24.90, 7), ("Dentist", 60.00, 16), ("Phone bill", 19.99, -2)].map { name, amount, inDays in
            Planned(type: .expense, amount: amount, categoryName: other.name, categoryEmoji: other.emoji, categoryColor: other.color, note: name,
                    date: Calendar.current.date(byAdding: .day, value: inDays, to: now) ?? now, isDone: inDays < 0)
        }
    }
}
