import SwiftUI

// MARK: Glass. Everything sits on it: a faint white fill with a hairline edge.

extension View {
    /// Glass behind this view, with rounded corners.
    func glass(radius: CGFloat = Metrics.radius) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Aura.glass))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Aura.border, lineWidth: 1))
    }

    /// Glass behind this view, as a capsule: header buttons, the period stepper, chips.
    func glassCapsule(strong: Bool = false, edge: Color = Aura.border) -> some View {
        background(Capsule().fill(strong ? Aura.glassStrong : Aura.glass))
            .overlay(Capsule().strokeBorder(edge, lineWidth: 1))
    }

    /// A glass card with the standard padding, as wide as it can be.
    func card(padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading).glass()
    }

    /// A glass card that holds rows: the rows bring their own padding.
    func listCard() -> some View {
        self.padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading).glass()
    }
}

/// The light behind a screen: three large, soft blobs of colour on black (teal top-left, blue right,
/// coral lower middle). Positions are in a 390-wide design space and scale with the width.
struct AuraGlow: View {
    var strength: Double = 1
    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 390
            ZStack {
                blob(Aura.glowTeal, 300, 40, 190, 0.55, k)
                blob(Aura.glowBlue, 280, 370, 290, 0.55, k)
                blob(Aura.glowCoral, 220, 200, 440, 0.34, k)
            }
        }
        .frame(height: 700)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func blob(_ color: Color, _ diameter: CGFloat, _ x: CGFloat, _ y: CGFloat, _ opacity: Double, _ k: CGFloat) -> some View {
        Circle().fill(color)
            .frame(width: diameter * k, height: diameter * k)
            .position(x: x * k, y: y * k)
            .blur(radius: 70 * k)
            .opacity(opacity * strength)
    }
}

// MARK: Type

/// Small caps label inside a hero or over a block.
struct Overline: View {
    var text: String
    var color: Color = Aura.secondary
    init(_ text: String, color: Color = Aura.secondary) { self.text = text; self.color = color }
    var body: some View {
        Text(text.uppercased()).font(.outfit(11)).tracking(1.5).foregroundColor(color).lineLimit(1)
    }
}

/// A figure with its decimals and currency set smaller and quieter: "+1.633" large, ",64 €" small.
struct SplitAmount: View {
    var text: String
    var size: CGFloat
    var light = false
    /// Size of the small part, as a share of the large part.
    var scale: CGFloat = 0.62
    var color: Color = Aura.text
    var body: some View {
        let cut = text.lastIndex(where: { $0 == "," }) ?? text.endIndex
        let big: Font = light ? .outfitLight(size) : .outfit(size)
        let small: Font = light ? .outfitLight(size * scale) : .outfit(size * scale)
        let whole = Text(String(text[..<cut])).font(big).foregroundColor(color)
        let rest = Text(String(text[cut...])).font(small).foregroundColor(Aura.secondary)
        (whole + rest)
            .tracking(-size * 0.02)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
    }
}

/// The one big figure on a screen, in Outfit Light.
struct HeroAmount: View {
    var text: String
    var size: CGFloat = 50
    var body: some View {
        SplitAmount(text: text, size: size, light: true, scale: 0.46).frame(maxWidth: .infinity)
    }
}

/// A small rounded tag: "48% of income spent", "+11% vs Nov". A tint makes it mint or coral.
struct Pill: View {
    var text: String
    var tint: Color? = nil
    var ink: Color? = nil
    init(_ text: String, tint: Color? = nil, ink: Color? = nil) { self.text = text; self.tint = tint; self.ink = ink }
    var body: some View {
        Text(text).font(.outfit(12)).foregroundColor(ink ?? tint ?? Aura.text).lineLimit(1)
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(Capsule().fill(tint.map { $0.opacity(0.18) } ?? Aura.glassStrong))
    }
}

extension Pill {
    /// A verdict: mint when good, coral when bad, plain glass when neither.
    static func verdict(_ text: String, good: Bool?) -> Pill {
        guard let g = good else { return Pill(text) }
        return g ? Pill(text, tint: Aura.income) : Pill(text, tint: Aura.expense, ink: Aura.expenseInk)
    }
}

/// A line in a card: label on the left, figure on the right, an optional colour dot before the label.
struct StatLine: View {
    var label: String
    var value: String
    var strong = false
    var color: Color = Aura.text
    var large = false
    var dot: Color? = nil
    var body: some View {
        let size: CGFloat = large ? 17 : 14.5
        let font: Font = strong ? .outfitMedium(size) : .outfit(size)
        HStack(spacing: 9) {
            if let d = dot { Circle().fill(d).frame(width: 8, height: 8) }
            Text(label).font(font).foregroundColor(strong ? Aura.text : Aura.secondary).lineLimit(1)
            Spacer(minLength: 10)
            Text(value).font(font).monospacedDigit().foregroundColor(color).lineLimit(1).layoutPriority(1)
        }
        .padding(.vertical, 8)
    }
}

/// A small glass card: a label over a figure. Three sit in a row under a hero.
struct StatCard: View {
    var label: String
    var value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.outfit(11)).foregroundColor(Aura.secondary).lineLimit(1)
            Text(value).font(.outfit(17)).monospacedDigit().foregroundColor(Aura.text).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12).padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }
}

/// A heading above a card: title on the left, a link or note on the right.
struct SectionHead<Trailing: View>: View {
    var title: String
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        HStack(alignment: .center) {
            Text(title).font(.outfitMedium(17)).foregroundColor(Aura.text).lineLimit(1)
            Spacer(minLength: 8)
            trailing()
        }
        .frame(minHeight: 30)
        .padding(.leading, 6).padding(.trailing, 6)
        .padding(.top, Metrics.section).padding(.bottom, 10)
        .id(title)
    }
}

extension SectionHead where Trailing == EmptyView {
    init(_ title: String) { self.init(title: title, trailing: { EmptyView() }) }
}

extension SectionHead where Trailing == Text {
    init(_ title: String, note: String) {
        self.init(title: title, trailing: { Text(note).font(.outfit(13)).foregroundColor(Aura.muted) })
    }
}

/// "Planned", "See all": the link beside a heading.
struct LinkLabel: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.outfit(13)).foregroundColor(Aura.secondary)
            .padding(.vertical, 6).contentShape(Rectangle())
    }
}

/// Sentences the app writes about your money. The words are quiet; the figures are brighter and a little
/// heavier so the eye finds them, and the one thing worth noticing is coloured.
enum Prose {
    /// Runs the parts together into one piece of text.
    static func join(_ parts: [Text]) -> Text {
        var out = Text("")
        for p in parts { out = out + p }
        return out
    }
    static func plain(_ s: String, size: CGFloat = 15) -> Text { Text(s).font(.outfit(size)).foregroundColor(Aura.secondary) }
    static func figure(_ s: String, size: CGFloat = 15) -> Text { Text(s).font(.outfitMedium(size)).foregroundColor(Aura.text) }
    static func flag(_ s: String, good: Bool, size: CGFloat = 15) -> Text {
        Text(s).font(.outfitMedium(size)).foregroundColor(good ? Aura.income : Aura.expenseInk)
    }
}

// MARK: Controls

/// Tabs in a glass capsule; a brighter capsule marks the chosen one.
struct SegTabs: View {
    var labels: [String]
    @Binding var selection: Int
    var body: some View {
        HStack(spacing: 0) {
            ForEach(labels.indices, id: \.self) { i in
                Button { withAnimation(.easeOut(duration: 0.2)) { selection = i } } label: {
                    Text(labels[i]).font(.outfitMedium(13.5)).lineLimit(1)
                        .foregroundColor(i == selection ? Aura.text : Aura.secondary)
                        .frame(maxWidth: .infinity).frame(height: 36)
                        .background(Capsule().fill(i == selection ? Aura.glassStrong : Color.clear))
                        .overlay(Capsule().strokeBorder(i == selection ? Aura.border : Color.clear, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glassCapsule()
    }
}

/// A glass capsule to choose from a set; the chosen one is brighter with a white edge.
struct Chip: View {
    var text: String
    var selected: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.outfit(13)).foregroundColor(selected ? Aura.text : Aura.secondary)
                .padding(.horizontal, 13).frame(height: 36)
                .glassCapsule(strong: selected, edge: selected ? Aura.text : Aura.border)
        }
        .buttonStyle(.plain)
    }
}

/// The gradient capsule that commits a form.
struct PrimaryButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.outfitMedium(16)).foregroundColor(.white)
                .frame(maxWidth: .infinity).frame(height: 56)
                .background(Capsule().fill(Aura.gradient))
        }
        .buttonStyle(.plain)
    }
}

/// A glass capsule button for the second thing on a screen.
struct GhostButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.outfitMedium(15)).foregroundColor(Aura.text)
                .frame(maxWidth: .infinity).frame(height: 52)
                .glassCapsule()
        }
        .buttonStyle(.plain)
    }
}

/// A round glass button with one icon: back, close.
struct CircleButton: View {
    var systemName: String
    var label: String
    var tint: Color = Aura.text
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName).font(.system(size: 16, weight: .medium)).foregroundColor(tint)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Aura.glass))
                .overlay(Circle().strokeBorder(Aura.border, lineWidth: 1))
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

/// An icon button that sits inside a header capsule.
struct PillIcon: View {
    var systemName: String
    var label: String
    var dim = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName).font(.system(size: 15, weight: .medium)).foregroundColor(Aura.text)
                .opacity(dim ? 0.3 : 1)
                .frame(width: 38, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

/// A glass field to type in.
struct GlassField: View {
    var placeholder: String
    @Binding var text: String
    var size: CGFloat = 15
    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundColor(Aura.muted))
            .font(.outfit(size)).foregroundColor(Aura.text)
            .padding(.horizontal, 16).padding(.vertical, 14)
            .glass(radius: 16)
    }
}

/// The amount as a large light figure with the currency after it.
struct AmountField: View {
    @Binding var text: String
    var size: CGFloat = 56
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            TextField("", text: $text, prompt: Text("0,00").foregroundColor(Aura.faint))
                .font(.outfitLight(size)).foregroundColor(Aura.text).keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: true, vertical: false)
            Text(Fmt.currency).font(.outfitLight(size * 0.5)).foregroundColor(Aura.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: Rows

/// The circle behind an emoji, tinted with the category's colour.
struct EmojiTile: View {
    var emoji: String
    /// "#RRGGBB", or nil for plain glass.
    var color: String? = nil
    var size: CGFloat = 42
    var body: some View {
        Text(emoji).font(.system(size: size * 0.43))
            .frame(width: size, height: size)
            .background(Circle().fill(color.map { Color(hexString: $0).opacity(0.25) } ?? Aura.track))
    }
}

/// The day in a circle.
struct DateCircle: View {
    var date: Date
    var body: some View {
        VStack(spacing: 0) {
            Text(Fmt.day(date)).font(.outfitMedium(16)).foregroundColor(Aura.text)
            Text(Fmt.month(date).uppercased()).font(.outfit(9.5)).tracking(0.8).foregroundColor(Aura.secondary)
        }
        .frame(width: 46, height: 46)
        .background(Circle().fill(Aura.track))
    }
}

/// The hairline between two rows in a card.
struct RowDivider: View {
    var body: some View { Rectangle().fill(Aura.divider).frame(height: 1).padding(.horizontal, 16) }
}

/// A thing with a name, a line of detail and a figure, in a card. `divider` draws the line to the next row.
struct NameRow<Leading: View>: View {
    var title: String
    var detail: String
    var value: String
    var valueColor: Color = Aura.text
    var detailColor: Color = Aura.muted
    var struck = false
    var divider = true
    @ViewBuilder var leading: () -> Leading
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                leading()
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.outfitMedium(15)).strikethrough(struck).foregroundColor(Aura.text).lineLimit(1)
                    if !detail.isEmpty { Text(detail).font(.outfit(12.5)).foregroundColor(detailColor).lineLimit(1) }
                }
                Spacer(minLength: 10)
                Text(value).font(.outfit(16)).monospacedDigit().foregroundColor(valueColor).lineLimit(1).layoutPriority(1)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            if divider { RowDivider() }
        }
        .contentShape(Rectangle())
    }
}

/// An entry: its category's emoji in a tinted circle, what it was, how much. Used by every list of entries.
struct EntryRow: View {
    var tx: Tx
    var showDate = true
    var divider = true
    var body: some View {
        let detail: String = showDate ? tx.categoryName + " · " + Fmt.dateShort(tx.date) : tx.categoryName
        NameRow(title: tx.title, detail: detail,
                value: Fmt.entry(tx.amount, income: tx.type == .income),
                valueColor: tx.type == .income ? Aura.income : Aura.text, detailColor: Aura.muted, struck: false, divider: divider) {
            EmojiTile(emoji: tx.categoryEmoji, color: tx.categoryColor)
        }
    }
}

/// A proportion under a row: a round-ended bar on a faint track, in the category's colour.
struct ShareBar: View {
    var fraction: Double
    var color: Color = Aura.accent
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Aura.track)
                Capsule().fill(color).frame(width: max(4, g.size.width * CGFloat(min(max(fraction, 0), 1))))
            }
        }
        .frame(height: 4)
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
