import Foundation

enum TxType: String, Codable, CaseIterable {
    case expense, income
}

struct Category: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var emoji: String
    var color: String
    var type: TxType
    var isDefault = false
}

/// One entry. Category name, emoji and colour are copied in, so history stays readable
/// if the category is later renamed or deleted (same as the Android app).
struct Tx: Identifiable, Codable, Hashable {
    var id = UUID()
    var type: TxType
    var amount: Double
    var categoryName: String
    var categoryEmoji: String
    var categoryColor: String
    var note: String = ""
    var date: Date

    /// What a row calls this entry: its note, or its category when there is none.
    var title: String { note.trimmingCharacters(in: .whitespaces).isEmpty ? categoryName : note }
    var signed: Double { type == .income ? amount : -amount }
}

struct Planned: Identifiable, Codable, Hashable {
    var id = UUID()
    var type: TxType
    var amount: Double
    var categoryName: String
    var categoryEmoji: String
    var categoryColor: String
    var note: String = ""
    var date: Date
    var isDone = false

    var title: String { note.trimmingCharacters(in: .whitespaces).isEmpty ? categoryName : note }
}

enum Defaults {
    static let expense: [Category] = [
        ("Food & Drink", "🍽️", "#FF8C42"), ("Groceries", "🛒", "#4CAF82"), ("Transport", "🚇", "#4A9EFF"),
        ("Housing & Rent", "🏠", "#A78BFA"), ("Utilities", "💡", "#F0B429"), ("Health", "❤️", "#FF5C7A"),
        ("Shopping", "🛍️", "#F472B6"), ("Entertainment", "🎬", "#22D3EE"), ("Travel", "✈️", "#2DD4A0"),
        ("Subscriptions", "📱", "#818CF8"), ("Personal Care", "💆", "#E879F9"), ("Savings", "💰", "#F0B429"),
        ("Other", "📦", "#94A3B8"),
    ].map { Category(name: $0.0, emoji: $0.1, color: $0.2, type: .expense, isDefault: true) }

    static let income: [Category] = [
        ("Salary", "💼", "#2DD4A0"), ("Freelance", "🖥️", "#4A9EFF"), ("Investments", "📈", "#F0B429"),
        ("Rental Income", "🏘️", "#A78BFA"), ("Gift", "🎁", "#F472B6"), ("Refund", "↩️", "#22D3EE"),
        ("Other Income", "💫", "#94A3B8"),
    ].map { Category(name: $0.0, emoji: $0.1, color: $0.2, type: .income, isDefault: true) }

    /// Colours offered when editing a category.
    static let palette = ["#FF8C42", "#4CAF82", "#4A9EFF", "#A78BFA", "#F0B429", "#FF5C7A", "#F472B6", "#22D3EE", "#2DD4A0", "#818CF8", "#E879F9", "#94A3B8"]
}
