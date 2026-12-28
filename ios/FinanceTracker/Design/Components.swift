import SwiftUI

// MARK: Rules. Structure is drawn with lines, not boxes.

struct Rule: View {
    var body: some View { Rectangle().fill(Ink.ink).frame(height: 1) }
}

/// Two hairlines: under a masthead, above a grand total.
struct DoubleRule: View {
    var body: some View { VStack(spacing: 2) { Rule(); Rule() } }
}

private struct HLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path(); p.move(to: CGPoint(x: 0.6, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
    }
}

/// A dotted hairline: between rows, and as the leader between a label and its figure.
struct DottedRule: View {
    var color: Color = Ink.dotted
    var body: some View {
        HLine().stroke(color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [0.01, 3])).frame(height: 1.2)
    }
}

// MARK: Type

/// Small caps label above a figure or a block.
struct Kick: View {
    var text: String
    var color: Color = Ink.muted
    init(_ text: String, color: Color = Ink.muted) { self.text = text; self.color = color }
    var body: some View {
        Text(text.uppercased()).font(.monoMedium(10)).tracking(1.6).foregroundColor(color).lineLimit(1)
    }
}

/// Label on the left, another on the right: "NET THIS PERIOD … DAY 22 OF 31".
struct KickRow: View {
    var left: String
    var right: String = ""
    var body: some View {
        HStack { Kick(left); Spacer(minLength: 8); if !right.isEmpty { Kick(right) } }
    }
}

/// The one big figure on a screen. Decimals and currency are set at about half size.
struct HeroAmount: View {
    var text: String
    var size: CGFloat = 74
    var color: Color = Ink.ink
    var body: some View {
        let cut = text.lastIndex(where: { $0 == "," }) ?? text.endIndex
        let whole = Text(String(text[..<cut])).font(.serif(size))
        let rest = Text(String(text[cut...])).font(.serif(size * 0.52))
        Prose.join([whole, rest])
            .tracking(-size * 0.03)
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A ledger line: label, dotted leader, figure.
struct LedgerRow: View {
    var label: String
    var value: String
    var strong = false
    var color: Color = Ink.ink
    var large = false
    var body: some View {
        let font: Font = strong ? .monoSemibold(large ? 15 : 13) : .mono(large ? 15 : 13)
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            Text(label).font(font).foregroundColor(Ink.ink).lineLimit(1).layoutPriority(1)
            DottedRule().frame(minWidth: 12).offset(y: -3)
            Text(value).font(font).foregroundColor(color).lineLimit(1).layoutPriority(2)
        }
        .padding(.vertical, 7)
    }
}

/// Section heading: italic serif on the left, a link or note on the right, a rule below.
struct SectionHead<Trailing: View>: View {
    var title: String
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .lastTextBaseline) {
                Text(title).font(.serifItalic(30)).foregroundColor(Ink.ink).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                trailing()
            }
            Rule()
        }
        .padding(.top, Metrics.section)
        .id(title)
    }
}

extension SectionHead where Trailing == EmptyView {
    init(_ title: String) { self.init(title: title, trailing: { EmptyView() }) }
}

extension SectionHead where Trailing == Kick {
    init(_ title: String, note: String) { self.init(title: title, trailing: { Kick(note) }) }
}

/// "REPORTS →": a caps link beside a heading or in a masthead.
struct LinkLabel: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(.monoMedium(10)).tracking(1.2).foregroundColor(Ink.ink)
            .padding(.vertical, 6).contentShape(Rectangle())
    }
}

/// The app name over a screen, with whatever belongs at the right of the masthead.
struct MastheadBar<Trailing: View>: View {
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        HStack { Kick("Finance Tracker", color: Ink.ink); Spacer(); trailing() }.frame(minHeight: 40)
    }
}

/// The big italic title: the month on Home, the screen's name elsewhere.
struct MastheadTitle: View {
    var text: String
    var size: CGFloat = 66
    var body: some View {
        Text(text).font(.serifItalic(size)).tracking(-size * 0.02).foregroundColor(Ink.ink)
            .lineLimit(1).minimumScaleFactor(0.5)
    }
}

/// Sentences the app writes about your money. Figures are underlined; the point is in coloured italics.
enum Prose {
    /// Runs the parts together into one piece of text.
    static func join(_ parts: [Text]) -> Text {
        var out = Text("")
        for p in parts { out = out + p }
        return out
    }
    static func plain(_ s: String, size: CGFloat = 22) -> Text { Text(s).font(.serif(size)).foregroundColor(Ink.ink) }
    static func figure(_ s: String, size: CGFloat = 22) -> Text { Text(s).font(.serif(size)).underline().foregroundColor(Ink.ink) }
    static func flag(_ s: String, good: Bool, size: CGFloat = 22) -> Text {
        Text(s).font(.serifItalic(size)).foregroundColor(good ? Ink.income : Ink.expense)
    }
}

// MARK: Controls

/// Section tabs on a rule; the chosen one is an ink block.
struct InkTabs: View {
    var labels: [String]
    @Binding var selection: Int
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { i in
                    Button { selection = i } label: {
                        Text(labels[i].uppercased()).font(.monoMedium(10)).tracking(1.4)
                            .foregroundColor(i == selection ? Ink.onInk : Ink.muted)
                            .frame(maxWidth: .infinity).frame(height: 40)
                            .background(i == selection ? Ink.ink : Color.clear)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Rule()
        }
    }
}

/// A box to tick: ink outline, filled with ink when chosen.
struct Chip: View {
    var text: String
    var selected: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.mono(12)).foregroundColor(selected ? Ink.onInk : Ink.ink)
                .padding(.horizontal, 10).frame(height: 34)
                .background(selected ? Ink.ink : Color.clear)
                .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// The ink rectangle that commits a form.
struct PrimaryButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title.uppercased()).font(.monoMedium(12)).tracking(1.7).foregroundColor(Ink.onInk)
                .frame(maxWidth: .infinity).frame(height: 56).background(Ink.ink)
        }
        .buttonStyle(.plain)
    }
}

/// "+ ENTRY": the ink pill that floats over a list.
struct FabPill: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                Text(title.uppercased()).font(.monoMedium(11)).tracking(1.5)
            }
            .foregroundColor(Ink.onInk).padding(.horizontal, 20).frame(height: 52)
            .background(Capsule().fill(Ink.ink))
        }
        .buttonStyle(.plain)
        .padding(20)
    }
}

/// The rubber stamp on Cash flow.
struct Stamp: View {
    var text: String
    var color: Color
    var body: some View {
        Text(text.uppercased()).font(.monoSemibold(11)).tracking(1.8).foregroundColor(color)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .overlay(Rectangle().strokeBorder(color, lineWidth: 2))
            .rotationEffect(.degrees(-2))
    }
}

/// The day in a box, like a date stamp.
struct DateBox: View {
    var date: Date
    var body: some View {
        VStack(spacing: 1) {
            Text(Fmt.day(date)).font(.serif(26)).foregroundColor(Ink.ink)
            Text(Fmt.month(date).uppercased()).font(.monoMedium(8.5)).tracking(1.2).foregroundColor(Ink.ink)
        }
        .frame(width: 46, height: 50)
        .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 1))
    }
}

// MARK: Rows

/// A thing with a name, a line of detail and a figure, over a dotted rule.
struct NameRow<Leading: View>: View {
    var title: String
    var detail: String
    var value: String
    var valueColor: Color = Ink.ink
    var detailColor: Color = Ink.muted
    var struck = false
    @ViewBuilder var leading: () -> Leading
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                leading()
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.serif(20)).strikethrough(struck).foregroundColor(Ink.ink).lineLimit(1)
                    if !detail.isEmpty { Text(detail).font(.mono(10.5)).foregroundColor(detailColor).lineLimit(1) }
                }
                Spacer(minLength: 10)
                Text(value).font(.monoMedium(13)).foregroundColor(valueColor).lineLimit(1)
            }
            .padding(.vertical, 10)
            DottedRule()
        }
        .contentShape(Rectangle())
    }
}

extension NameRow where Leading == EmptyView {
    init(title: String, detail: String, value: String, valueColor: Color = Ink.ink, detailColor: Color = Ink.muted) {
        self.init(title: title, detail: detail, value: value, valueColor: valueColor, detailColor: detailColor, struck: false, leading: { EmptyView() })
    }
}

/// An entry: date, what it was, how much. Used by every list of entries.
struct EntryRow: View {
    var tx: Tx
    var showDate = true
    var body: some View {
        NameRow(title: tx.title, detail: tx.categoryName,
                value: (tx.type == .income ? "+" : "−") + Fmt.plain(tx.amount),
                valueColor: tx.type == .income ? Ink.income : Ink.ink, detailColor: Ink.muted, struck: false) {
            if showDate {
                Text(Fmt.dateShort(tx.date).uppercased()).font(.mono(10.5)).tracking(0.4).foregroundColor(Ink.muted)
                    .frame(width: 56, alignment: .leading)
            }
        }
    }
}

/// A proportion under a row: a flat ink bar as long as its share of the largest.
struct ShareBar: View {
    var fraction: Double
    var body: some View {
        GeometryReader { g in
            Rectangle().fill(Ink.ink).frame(width: max(2, g.size.width * CGFloat(min(max(fraction, 0), 1))))
        }
        .frame(height: 3)
    }
}

/// Wraps chips onto as many lines as they need.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { x = 0; y += line + lineSpacing; line = 0 }
            x += s.width + spacing; line = max(line, s.height); widest = max(widest, x - spacing)
        }
        return CGSize(width: width.isFinite ? width : widest, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += line + lineSpacing; line = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; line = max(line, s.height)
        }
    }
}

/// The dotted end mark under a statement.
struct EndMark: View {
    var body: some View {
        Text("· · ·").font(.monoMedium(10)).tracking(3).foregroundColor(Ink.muted)
            .frame(maxWidth: .infinity).padding(.top, 26)
    }
}
