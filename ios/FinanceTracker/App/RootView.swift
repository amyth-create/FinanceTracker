import SwiftUI

/// What the entry form is editing; nil `tx` means a new entry.
struct EntryTarget: Identifiable {
    let id = UUID()
    var tx: Tx?
}

/// Which tab is showing and which sheets are up. Shared so any screen can open the entry form or switch tab.
final class Nav: ObservableObject {
    @Published var tab = 0
    @Published var entry: EntryTarget?
    @Published var showSettings = false
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @StateObject private var nav = Nav()

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch nav.tab {
                case 0: HomeView()
                case 1: ActivityView()
                case 2: ReportsView()
                default: PlannedView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            TabBar(selection: $nav.tab)
        }
        .background(Ink.bg.ignoresSafeArea())
        .environmentObject(nav)
        .fullScreenCover(item: $nav.entry) { target in
            EntryFormView(editing: target.tx).environmentObject(store)
        }
        .sheet(isPresented: $nav.showSettings) {
            SettingsView().environmentObject(store)
        }
        .onAppear(perform: applyLaunchOptions)
    }

    private func applyLaunchOptions() {
        switch LaunchOptions.screen {
        case "activity": nav.tab = 1
        case "reports": nav.tab = 2
        case "planned": nav.tab = 3
        case "entry": nav.entry = EntryTarget(tx: nil)
        case "settings": nav.showSettings = true
        default: break
        }
    }
}

/// Bottom navigation: four words in caps; an ink bar hangs from the double rule over the current one.
struct TabBar: View {
    @Binding var selection: Int
    private let labels = ["Home", "Activity", "Reports", "Planned"]

    var body: some View {
        VStack(spacing: 0) {
            DoubleRule()
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { i in
                    Button { selection = i } label: { label(i) }.buttonStyle(.plain)
                }
            }
        }
        .background(Ink.bg)
    }

    private func label(_ i: Int) -> some View {
        Text(labels[i].uppercased()).font(.monoMedium(10)).tracking(1.4)
            .foregroundColor(i == selection ? Ink.ink : Ink.muted)
            .frame(maxWidth: .infinity).frame(height: 50)
            .overlay(alignment: .top) {
                Rectangle().fill(Ink.ink).frame(width: 44, height: 5).offset(y: -4).opacity(i == selection ? 1 : 0)
            }
            .contentShape(Rectangle())
    }
}

/// A screen that scrolls, with the page margins and room at the bottom for a floating button.
struct Page<Content: View>: View {
    var bottomSpace: CGFloat = 110
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content() }
                    .padding(.horizontal, Metrics.margin)
                    .padding(.top, 4)
                    .padding(.bottom, bottomSpace)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 1)   // keeps scrolled content from showing through the status bar
            .background(Ink.bg)
            .onAppear {
                // Screenshots can ask to start at a section (see LaunchOptions).
                guard let anchor = LaunchOptions.anchor else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo(anchor, anchor: .top) }
            }
        }
    }
}

/// "← November": an underlined link that steps through periods.
struct StepLink: View {
    var text: String
    var faint = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.mono(11)).underline(!faint).foregroundColor(faint ? Ink.faint : Ink.ink)
                .padding(.vertical, 8).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private func stepName(_ p: Period, from: Period) -> String {
    (p.granularity != .year && p.year != from.year) ? p.headline + " " + String(p.year) : p.headline
}

/// The masthead on Home: the month as the headline with a small year, and links to step back and forward.
struct PeriodMasthead: View {
    @Binding var period: Period
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 6) {
                MastheadTitle(text: period.headline)
                if period.granularity != .year {
                    Text(String(period.year)).font(.monoMedium(11)).tracking(1.3).foregroundColor(Ink.ink).padding(.top, 14)
                }
            }
            HStack(spacing: 18) {
                StepLink(text: "← " + stepName(period.previous, from: period)) { period = period.previous }
                StepLink(text: stepName(period.next, from: period) + " →", faint: period.next.start > Date()) { period = period.next }
            }
        }
    }
}

/// The one-line form used under another headline: "← November   DECEMBER 2026   January →".
/// Tapping the middle chooses month, quarter or year.
struct PeriodStepper: View {
    @Binding var period: Period
    var body: some View {
        HStack {
            StepLink(text: "← " + stepName(period.previous, from: period)) { period = period.previous }
            Spacer(minLength: 4)
            Menu {
                Button("Month") { period = period.with(.month) }
                Button("Quarter") { period = period.with(.quarter) }
                Button("Year") { period = period.with(.year) }
            } label: {
                Text(period.label.uppercased()).font(.monoSemibold(11)).tracking(1.3).foregroundColor(Ink.ink).lineLimit(1)
            }
            Spacer(minLength: 4)
            StepLink(text: stepName(period.next, from: period) + " →", faint: period.next.start > Date()) { period = period.next }
        }
    }
}
