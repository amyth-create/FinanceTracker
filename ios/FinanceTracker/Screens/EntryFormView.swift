import SwiftUI

/// New entry. Amount first, because that is what you came to write down.
struct EntryFormView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    var editing: Tx?
    @State private var type = 0
    @State private var amount = ""
    @State private var note = ""
    @State private var date = Date()
    @State private var categoryName: String?
    @State private var otherDay = false
    @State private var problem = ""
    @State private var confirmDelete = false
    @FocusState private var amountFocused: Bool

    private var txType: TxType { type == 0 ? .expense : .income }
    private var isToday: Bool { Calendar.current.isDateInToday(date) }
    private var isYesterday: Bool { Calendar.current.isDateInYesterday(date) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(editing == nil ? "New entry" : "Edit entry").font(.outfitMedium(17)).foregroundColor(Aura.text)
                HStack {
                    CircleButton(systemName: "arrow.left", label: "Back") { dismiss() }
                    Spacer()
                    if editing != nil {
                        CircleButton(systemName: "trash", label: "Delete", tint: Aura.danger) { confirmDelete = true }
                    }
                }
            }
            .padding(.horizontal, Metrics.margin).padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SegTabs(labels: ["Expense", "Income"], selection: $type).padding(.top, 18)
                    Group {
                        Overline("Amount").frame(maxWidth: .infinity).padding(.top, 28)
                        AmountField(text: $amount).focused($amountFocused)
                        FormLabel("Category").padding(.top, 26)
                        FlowLayout {
                            ForEach(store.categories(txType)) { c in
                                Chip(text: c.emoji + " " + c.name, selected: categoryName == c.name) { categoryName = c.name }
                            }
                        }
                        .padding(.top, 8)
                    }
                    FormLabel("Date").padding(.top, 20)
                    dateChips.padding(.top, 8)
                    FormLabel("Note (optional)").padding(.top, 20)
                    GlassField(placeholder: "What was this for?", text: $note).padding(.top, 8)
                    if !problem.isEmpty { Text(problem).font(.outfit(13)).foregroundColor(Aura.expenseInk).padding(.top, 14).padding(.leading, 6) }
                }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 24)
            }
            PrimaryButton(title: txType == .expense ? "Save expense" : "Save income") { save() }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 16).padding(.top, 4)
        }
        .background(PageBackground(glow: 0.7))
        .onAppear(perform: load)
        .onChange(of: type) { _ in
            if let n = categoryName, !store.categories(txType).contains(where: { $0.name == n }) { categoryName = nil }
        }
        .alert("Delete this entry?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { if let tx = editing { store.delete(tx) }; dismiss() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("This cannot be undone.") }
    }

    @ViewBuilder private var dateChips: some View {
        FlowLayout {
            Chip(text: "Today", selected: isToday && !otherDay) { date = Date(); otherDay = false }
            Chip(text: "Yesterday", selected: isYesterday && !otherDay) {
                date = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date(); otherDay = false
            }
            Chip(text: (otherDay || !(isToday || isYesterday)) ? Fmt.date(date) : "Other day…", selected: otherDay || !(isToday || isYesterday)) { otherDay = true }
        }
        if otherDay {
            DatePicker("", selection: $date, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.graphical).labelsHidden().tint(Aura.accent)
        }
    }

    private func load() {
        guard let tx = editing else { amountFocused = true; return }
        type = tx.type == .expense ? 0 : 1
        amount = Fmt.plain(tx.amount)
        note = tx.note
        date = tx.date
        categoryName = tx.categoryName
    }

    private func save() {
        guard let a = Fmt.parseAmount(amount), a > 0 else { problem = "Enter an amount."; return }
        guard let name = categoryName else { problem = "Choose a category."; return }
        // A category that has since been deleted keeps the look it had on the entry being edited.
        let cat = store.categories(txType).first { $0.name == name }
        var tx = editing ?? Tx(type: txType, amount: a, categoryName: name, categoryEmoji: "", categoryColor: "#94A3B8", date: date)
        tx.type = txType; tx.amount = a; tx.date = date
        tx.note = note.trimmingCharacters(in: .whitespaces)
        tx.categoryName = name
        if let c = cat { tx.categoryEmoji = c.emoji; tx.categoryColor = c.color }
        store.upsert(tx)
        dismiss()
    }
}
