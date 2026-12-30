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
        ZStack(alignment: .bottom) {
            ZStack {
                switch nav.tab {
                case 0: HomeView()
                case 1: ActivityView()
                case 2: ReportsView()
                default: PlannedView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The navigation floats over the screen; the button in its middle adds an entry from any tab.
            TabBar(selection: $nav.tab) { nav.entry = EntryTarget(tx: nil) }
                .padding(.horizontal, 14).padding(.bottom, 6)
        }
        .background(Aura.bg.ignoresSafeArea())
        .environmentObject(nav)
        .fullScreenCover(item: $nav.entry) { target in
            EntryFormView(editing: target.tx).environmentObject(store).preferredColorScheme(.dark)
        }
        .sheet(isPresented: $nav.showSettings) {
            SettingsView().environmentObject(store).preferredColorScheme(.dark)
        }
        // One theme: the app is dark whatever the system setting.
        .preferredColorScheme(.dark)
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

/// Bottom navigation: a floating glass bar with four tabs, icon over label, and the round gradient
/// add button raised in the middle.
struct TabBar: View {
    @Binding var selection: Int
    var add: () -> Void
    private let labels = ["Home", "Activity", "Reports", "Planned"]
    private let icons = ["house.fill", "list.bullet.rectangle", "chart.bar", "calendar"]

    var body: some View {
        HStack(spacing: 0) {
            tab(0)
            tab(1)
            Button(action: add) {
                Image(systemName: "plus").font(.system(size: 22, weight: .medium)).foregroundColor(.white)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Aura.gradient))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
                    .shadow(color: Aura.accentStart.opacity(0.4), radius: 12, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            .offset(y: -14)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("New entry")
            tab(2)
            tab(3)
        }
        .frame(height: 68)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Aura.border, lineWidth: 1))
    }

    private func tab(_ i: Int) -> some View {
        Button { selection = i } label: {
            VStack(spacing: 4) {
                Image(systemName: icons[i]).font(.system(size: 19))
                Text(labels[i]).font(.outfit(10.5))
            }
            .foregroundColor(i == selection ? Color.white : Color.white.opacity(0.5))
            .frame(maxWidth: .infinity).frame(height: 68)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A screen that scrolls: black, with the glow behind it, the page margins, and room at the bottom
/// for the floating navigation.
struct Page<Content: View>: View {
    var bottomSpace: CGFloat = Metrics.navClearance
    /// How bright the lights are; secondary screens are quieter.
    var glow: Double = 1
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content() }
                    .padding(.horizontal, Metrics.margin)
                    .padding(.top, 8)
                    .padding(.bottom, bottomSpace)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 1)   // keeps scrolled content from showing through the status bar
            .background(PageBackground(glow: glow))
            .onAppear {
                // Screenshots can ask to start at a section (see LaunchOptions).
                guard let anchor = LaunchOptions.anchor else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo(anchor, anchor: .top) }
            }
        }
    }
}

/// Black with the three lights at the top. Fixed behind a screen, so it runs under the status bar.
struct PageBackground: View {
    var glow: Double = 1
    var card = false
    var body: some View {
        ZStack(alignment: .top) {
            (card ? Aura.card : Aura.bg)
            AuraGlow(strength: glow)
        }
        .ignoresSafeArea()
    }
}

/// A screen's header: a quiet line over the title on the left, and whatever belongs on the right.
struct ScreenHeader<Trailing: View>: View {
    var kicker: String = ""
    var title: String
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                if !kicker.isEmpty { Text(kicker).font(.outfit(13)).foregroundColor(Aura.secondary).lineLimit(1) }
                Text(title).font(.outfitMedium(23)).tracking(-0.2).foregroundColor(Aura.text).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 8)
            trailing()
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 4)
    }
}

/// The period in a glass capsule, with a way to step through time: ( ‹  December 2026  › ).
/// Tapping the middle chooses month, quarter or year.
struct PeriodStepper: View {
    @Binding var period: Period
    var body: some View {
        HStack(spacing: 0) {
            PillIcon(systemName: "chevron.left", label: "Previous period") { period = period.previous }
            Spacer(minLength: 4)
            Menu {
                Button("Month") { period = period.with(.month) }
                Button("Quarter") { period = period.with(.quarter) }
                Button("Year") { period = period.with(.year) }
            } label: {
                Text(period.label).font(.outfitMedium(15)).foregroundColor(Aura.text).lineLimit(1)
                    .frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
            }
            Spacer(minLength: 4)
            PillIcon(systemName: "chevron.right", label: "Next period", dim: period.next.start > Date()) { period = period.next }
        }
        .padding(.horizontal, 2)
        .glassCapsule()
    }
}
