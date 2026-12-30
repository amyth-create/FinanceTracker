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
        Page(glow: 0.7) {
            ScreenHeader(kicker: tally(upcoming.count, done.count), title: "Planned") {
                // The add button in the navigation adds an entry; a plan is added here.
                Button { adding = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                        Text("Plan").font(.outfitMedium(14))
                    }
                    .foregroundColor(Aura.text)
                    .padding(.leading, 12).padding(.trailing, 16).frame(height: 40)
                    .glassCapsule()
                }
                .buttonStyle(.plain).accessibilityLabel("Plan a payment")
            }
            VStack(spacing: 4) {
                Overline("Still to pay")
                HeroAmount(text: Fmt.amount(out), size: 46)
                if inc > 0 { Pill("+" + Fmt.plain(inc) + " expected in", tint: Aura.income) }
                Text("Tick the circle when it is paid.").font(.outfit(12)).foregroundColor(Aura.muted).padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18).padding(.horizontal, 16)
            .glass()
            .padding(.top, 16)
            if store.planned.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Nothing planned.").font(.outfitMedium(17)).foregroundColor(Aura.text)
                    Text("Tap Plan to note a payment that is coming.").font(.outfit(14)).foregroundColor(Aura.muted)
                }
                .card()
                .padding(.top, 22)
            }
            if !upcoming.isEmpty { group("Upcoming", upcoming) }
            if !done.isEmpty { group("Paid", done) }
        }
        .sheet(isPresented: $adding) { PlanFormView().environmentObject(store).preferredColorScheme(.dark) }
    }

    private func tally(_ toPay: Int, _ paid: Int) -> String { "\(toPay) to pay · \(paid) paid" }

    @ViewBuilder private func group(_ title: String, _ items: [Planned]) -> some View {
        HStack(alignment: .center) {
            Text(title).font(.outfitMedium(15)).foregroundColor(Aura.text)
            Spacer()
            Text(String(items.count)).font(.outfit(13)).foregroundColor(Aura.muted)
        }
        .padding(.horizontal, 6).padding(.top, 22).padding(.bottom, 10)
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, p in row(p, divider: i < items.count - 1) }
        }
        .listCard()
    }

    private func row(_ p: Planned, divider: Bool) -> some View {
        let overdue = !p.isDone && Fmt.daysUntil(p.date) < 0
        let rel = p.isDone ? "Paid" : Fmt.due(p.date)
        let detail = p.note.trimmingCharacters(in: .whitespaces).isEmpty ? rel : rel + " · " + p.categoryName
        // A paid row is dimmed, but its tick and its slice of the card are not.
        let fade: Double = p.isDone ? 0.5 : 1
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                DateCircle(date: p.date).opacity(fade)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.title).font(.outfitMedium(15)).strikethrough(p.isDone).foregroundColor(Aura.text).lineLimit(1)
                    Text(detail).font(.outfit(12.5)).foregroundColor(overdue ? Aura.expenseInk : Aura.muted).lineLimit(1)
                }
                .opacity(fade)
                Spacer(minLength: 6)
                Text(Fmt.entry(p.amount, income: p.type == .income)).font(.outfit(16)).monospacedDigit()
                    .foregroundColor(p.type == .income ? Aura.income : Aura.text).opacity(fade)
                Button { store.toggleDone(p) } label: {
                    Image(systemName: p.isDone ? "checkmark.circle.fill" : "circle").font(.system(size: 24))
                        .foregroundColor(p.isDone ? Aura.accent : Aura.muted)
                        .frame(width: 40, height: 44)
                }
                .buttonStyle(.plain).accessibilityLabel(p.isDone ? "Mark unpaid" : "Mark paid")
            }
            .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 10)
            if divider { RowDivider() }
        }
        .contentShape(Rectangle())
        .contextMenu { Button(role: .destructive) { store.delete(p) } label: { Label("Delete", systemImage: "trash") } }
    }
}

/// "Plan a payment": the same form as a new entry, with a date in the future.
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
                    Text("Plan a payment").font(.outfitMedium(20)).foregroundColor(Aura.text)
                    Spacer()
                    Button { dismiss() } label: { LinkLabel("Cancel") }.buttonStyle(.plain)
                }
                .padding(.top, 22).padding(.horizontal, 4)
                SegTabs(labels: ["Expense", "Income"], selection: $type).padding(.top, 14)
                Group {
                    Overline("Amount").frame(maxWidth: .infinity).padding(.top, 22)
                    AmountField(text: $amount, size: 44)
                    FormLabel("What for").padding(.top, 18)
                    GlassField(placeholder: "e.g. Flight to Berlin", text: $note).padding(.top, 8)
                }
                FormLabel("When").padding(.top, 18)
                DatePicker("", selection: $date, displayedComponents: .date).labelsHidden().tint(Aura.accent).padding(.top, 6)
                FormLabel("Category").padding(.top, 14)
                FlowLayout {
                    ForEach(store.categories(type == 0 ? .expense : .income)) { c in
                        Chip(text: c.emoji + " " + c.name, selected: category?.id == c.id) { category = c }
                    }
                }
                .padding(.top, 8)
                if !problem.isEmpty { Text(problem).font(.outfit(13)).foregroundColor(Aura.expenseInk).padding(.top, 14) }
                PrimaryButton(title: "Add to plan") { save() }.padding(.top, 22)
            }
            .padding(.horizontal, Metrics.margin).padding(.bottom, 30)
        }
        .background(Aura.card.ignoresSafeArea())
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

/// The label over a field in a form.
struct FormLabel: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.outfit(13)).foregroundColor(Aura.secondary).padding(.leading, 6)
    }
}
