import Foundation
import SwiftUI

/// Everything the app knows, kept in one JSON file on the device. No accounts, no network.
final class Store: ObservableObject {
    @Published private(set) var txs: [Tx] = []
    @Published private(set) var categories: [Category] = []
    @Published private(set) var planned: [Planned] = []

    private struct Snapshot: Codable {
        var txs: [Tx]
        var categories: [Category]
        var planned: [Planned]
    }

    private let url: URL

    init(fileName: String = "finance.json") {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent(fileName)
        if let data = try? Data(contentsOf: url), let s = try? Store.decoder.decode(Snapshot.self, from: data) {
            txs = s.txs; categories = s.categories; planned = s.planned
        }
        if categories.isEmpty { categories = Defaults.expense + Defaults.income; save() }
    }

    /// A store filled with sample data in its own file, for screenshots. Real data is not touched.
    static func sample() -> Store {
        let s = Store(fileName: "sample.json")
        s.categories = Defaults.expense + Defaults.income
        s.txs = SampleData.entries()
        s.planned = SampleData.planned()
        s.save()
        return s
    }

    private static let decoder: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()
    private static let encoder: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; return e }()

    private func save() {
        guard let data = try? Store.encoder.encode(Snapshot(txs: txs, categories: categories, planned: planned)) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: Entries

    /// Newest first.
    var sorted: [Tx] { txs.sorted { $0.date > $1.date } }
    var balance: Double { txs.reduce(0) { $0 + $1.signed } }

    func upsert(_ tx: Tx) {
        if let i = txs.firstIndex(where: { $0.id == tx.id }) { txs[i] = tx } else { txs.append(tx) }
        save()
    }

    func delete(_ tx: Tx) { txs.removeAll { $0.id == tx.id }; save() }

    // MARK: Categories

    func categories(_ type: TxType) -> [Category] {
        categories.filter { $0.type == type }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func upsert(_ c: Category) {
        if let i = categories.firstIndex(where: { $0.id == c.id }) { categories[i] = c } else { categories.append(c) }
        save()
    }

    func delete(_ c: Category) { categories.removeAll { $0.id == c.id }; save() }

    // MARK: Planned

    func upsert(_ p: Planned) {
        if let i = planned.firstIndex(where: { $0.id == p.id }) { planned[i] = p } else { planned.append(p) }
        save()
    }

    func delete(_ p: Planned) { planned.removeAll { $0.id == p.id }; save() }

    /// Ticking a planned payment records it as an entry dated today; unticking only clears the tick.
    func toggleDone(_ p: Planned) {
        var q = p; q.isDone.toggle()
        if q.isDone {
            txs.append(Tx(type: p.type, amount: p.amount, categoryName: p.categoryName, categoryEmoji: p.categoryEmoji,
                          categoryColor: p.categoryColor, note: p.note, date: Date()))
        }
        upsert(q)
    }

    // MARK: CSV (same format as the Android app: Date,Type,Amount,Category,Note)

    func exportCSV() -> String {
        var out = "Date,Type,Amount,Category,Note\n"
        for tx in sorted {
            let cat = tx.categoryName.replacingOccurrences(of: ",", with: " ")
            let note = tx.note.replacingOccurrences(of: ",", with: " ").replacingOccurrences(of: "\n", with: " ")
            out += "\(Store.isoDay.string(from: tx.date)),\(tx.type.rawValue),\(tx.amount),\(cat),\(note)\n"
        }
        return out
    }

    /// Writes the export to a temporary file and returns its location, for the share sheet.
    func exportFile() -> URL? {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("finance_transactions.csv")
        do { try exportCSV().write(to: u, atomically: true, encoding: .utf8); return u } catch { return nil }
    }

    struct ImportResult { var imported = 0, skipped = 0, newCategories = 0 }

    @discardableResult
    func importCSV(_ content: String) -> ImportResult {
        var r = ImportResult()
        var byKey: [String: Category] = [:]
        categories.forEach { byKey[$0.type.rawValue + "|" + $0.name.lowercased()] = $0 }
        let lines = content.components(separatedBy: .newlines)
        for (i, raw) in lines.enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let lower = line.lowercased()
            if i == 0 && lower.hasPrefix("date") && lower.contains("amount") { continue }
            let parts = line.components(separatedBy: ",")
            guard parts.count >= 4,
                  let date = Store.parseDate(parts[0].trimmingCharacters(in: .whitespaces)),
                  let type = Store.parseType(parts[1]),
                  let amount = Fmt.parseAmount(parts[2]) else { r.skipped += 1; continue }
            let name = parts[3].trimmingCharacters(in: .whitespaces)
            if name.isEmpty { r.skipped += 1; continue }
            let note = parts.count >= 5 ? parts[4...].joined(separator: ",").trimmingCharacters(in: .whitespaces) : ""
            let key = type.rawValue + "|" + name.lowercased()
            var cat = byKey[key]
            if cat == nil {
                let fresh = Category(name: name, emoji: type == .income ? "💫" : "📦", color: "#94A3B8", type: type)
                categories.append(fresh); byKey[key] = fresh; cat = fresh; r.newCategories += 1
            }
            txs.append(Tx(type: type, amount: amount, categoryName: cat!.name, categoryEmoji: cat!.emoji, categoryColor: cat!.color, note: note, date: date))
            r.imported += 1
        }
        save()
        return r
    }

    private static func parseType(_ raw: String) -> TxType? {
        let s = raw.trimmingCharacters(in: .whitespaces).lowercased()
        if s.hasPrefix("inc") { return .income }
        if s.hasPrefix("exp") { return .expense }
        return nil
    }

    /// Dates are written as 2026-12-28: no month names, so a file reads the same on any phone in any language.
    private static let isoDay: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f
    }()

    private static func parseDate(_ s: String) -> Date? {
        // The Android app writes "3 Dec 2026" in the phone's language, so month names are tried in a few locales.
        let locales = [Locale(identifier: "en_US_POSIX"), Fmt.wordsLocale, Locale(identifier: "en_US"), Locale.current]
        for pattern in ["yyyy-MM-dd", "d MMM yyyy", "dd/MM/yyyy", "d/M/yyyy", "dd.MM.yyyy"] {
            for locale in (pattern.contains("MMM") ? locales : [locales[0]]) {
                let f = DateFormatter(); f.locale = locale; f.dateFormat = pattern; f.isLenient = false
                // Noon, so the entry stays on its day whatever the time zone does.
                if let d = f.date(from: s) { return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: d) ?? d }
            }
        }
        return nil
    }
}
