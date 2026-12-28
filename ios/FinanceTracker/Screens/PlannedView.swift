import SwiftUI

/// Planned: what is still to pay, as a figure, then a checklist to tick off.
struct PlannedView: View {
    @EnvironmentObject private var store: Store
    @State private var adding = false

    var body: some View {
        let upcoming = store.planned.filter { !$0.isDone }.sorted { $0.date < $1.date }
        let done = store.planned.filter { $0.isDone }.sorted { $0.date > $1.date }
        let out = upcoming.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
        let inc = upcoming.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }

        Page {
            MastheadBar { EmptyView() }
            MastheadTitle(text: "Planned")
            DoubleRule().padding(.top, 10)
            KickRow(left: "Still to pay", right: tally(upcoming.count, done.count)).padding(.top, 14)
            HeroAmount(text: Fmt.amount(out), size: 60).padding(.top, 2)
            if inc > 0 {
                Text("+" + Fmt.plain(inc) + " expected in").font(.monoMedium(12)).foregroundColor(Ink.income)
            }
            Text("Tick a box when it is paid.").font(.mono(11)).foregroundColor(Ink.muted).padding(.top, 6)

            if store.planned.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Prose.plain("Nothing planned.")
                    Text("Tap Plan to note a payment that is coming.").font(.mono(11)).foregroundColor(Ink.muted)
                }
                .padding(.top, 30)
            }
            if !upcoming.isEmpty { group("Upcoming", upcoming) }
            if !done.isEmpty { group("Paid", done) }
        }
        .overlay(alignment: .bottomTrailing) { FabPill(title: "Plan") { adding = true } }
        .sheet(isPresented: $adding) { PlanFormView().environmentObject(store) }
    }

    private func tally(_ toPay: Int, _ paid: Int) -> String { "\(toPay) to pay · \(paid) paid" }

    @ViewBuilder private func group(_ title: String, _ items: [Planned]) -> some View {
        VStack(spacing: 7) {
            HStack(alignment: .lastTextBaseline) {
                Kick(title, color: Ink.ink); Spacer()
                Text(String(items.count)).font(.monoMedium(10.5)).foregroundColor(Ink.muted)
            }
            Rule()
        }
        .padding(.top, 26)
        ForEach(items) { p in row(p) }
    }

    private func row(_ p: Planned) -> some View {
        let overdue = !p.isDone && Fmt.daysUntil(p.date) < 0
        let rel = p.isDone ? "Paid" : Fmt.due(p.date)
        let detail = p.note.trimmingCharacters(in: .whitespaces).isEmpty ? rel : rel + " · " + p.categoryName
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                DateBox(date: p.date).padding(.trailing, 14)
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.title).font(.serif(20)).strikethrough(p.isDone).foregroundColor(Ink.ink).lineLimit(1)
                    Text(detail).font(.mono(10.5)).foregroundColor(overdue ? Ink.expense : Ink.muted).lineLimit(1)
                }
                Spacer(minLength: 10)
                Text((p.type == .income ? "+" : "−") + Fmt.plain(p.amount)).font(.monoMedium(13))
                    .foregroundColor(p.type == .income ? Ink.income : Ink.ink)
                Button { store.toggleDone(p) } label: {
                    Image(systemName: p.isDone ? "checkmark.square.fill" : "square").font(.system(size: 22)).foregroundColor(Ink.ink)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain).accessibilityLabel(p.isDone ? "Mark unpaid" : "Mark paid")
            }
            .padding(.vertical, 8)
            DottedRule()
        }
        .opacity(p.isDone ? 0.55 : 1)
        .contentShape(Rectangle())
        .contextMenu { Button(role: .destructive) { store.delete(p) } label: { Label("Delete", systemImage: "trash") } }
    }
}

/// "Plan a payment": the same slip as a new entry, with a date in the future.
struct PlanFormView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var type = 0
    @State private var amount = ""
    @State private var note = ""
    @State private var date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var category: Category?
    @State private var problem = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Plan a payment").font(.serifItalic(30)).foregroundColor(Ink.ink)
                    Spacer()
                    Button { dismiss() } label: { LinkLabel("Cancel") }.buttonStyle(.plain)
                }
                .padding(.top, 22)
                InkTabs(labels: ["Expense", "Income"], selection: $type).padding(.top, 10)

                Group {
                    Kick("Amount").padding(.top, 18)
                    AmountField(text: $amount, size: 44)
                    Rule()

                    Kick("What for").padding(.top, 20)
                    TextField("e.g. Flight to Berlin", text: $note).font(.serif(20)).foregroundColor(Ink.ink).padding(.vertical, 10)
                    Rule()
                }

                Kick("When").padding(.top, 20)
                DatePicker("", selection: $date, displayedComponents: .date).labelsHidden().tint(Ink.ink).padding(.vertical, 6)

                Kick("Category").padding(.top, 14)
                FlowLayout {
                    ForEach(store.categories(type == 0 ? .expense : .income)) { c in
                        Chip(text: c.emoji + " " + c.name, selected: category?.id == c.id) { category = c }
                    }
                }
                .padding(.top, 8)

                if !problem.isEmpty { Text(problem).font(.mono(11)).foregroundColor(Ink.expense).padding(.top, 14) }
                PrimaryButton(title: "Add to plan") { save() }.padding(.top, 22)
            }
            .padding(.horizontal, Metrics.margin).padding(.bottom, 30)
        }
        .background(Ink.card.ignoresSafeArea())
        .onChange(of: type) { _ in category = nil }
    }

    private func save() {
        guard let a = Fmt.parseAmount(amount), a > 0 else { problem = "Enter an amount."; return }
        guard let c = category else { problem = "Choose a category."; return }
        store.upsert(Planned(type: c.type, amount: a, categoryName: c.name, categoryEmoji: c.emoji, categoryColor: c.color,
                             note: note.trimmingCharacters(in: .whitespaces), date: date))
        dismiss()
    }
}

/// The amount as a large serif figure on a line, with the currency after it.
struct AmountField: View {
    @Binding var text: String
    var size: CGFloat = 68
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            TextField("0,00", text: $text)
                .font(.serif(size)).foregroundColor(Ink.ink).keyboardType(.decimalPad)
            Text(Fmt.currency).font(.serif(size * 0.52)).foregroundColor(Ink.muted)
        }
    }
}
