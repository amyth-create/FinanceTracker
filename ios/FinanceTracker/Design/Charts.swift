import SwiftUI
import UIKit

/// Every chart shares one look: rounded bars and round-capped lines in the accent gradient, quiet white
/// for "the others", coral for an average, a projection or a selection, and a white dot with a halo on
/// the point that is now.
enum ChartStyle {
    static func label(_ s: String, color: Color = Aura.muted, strong: Bool = false, size: CGFloat = 10.5) -> Text {
        Text(s).font(strong ? .outfitMedium(size) : .outfit(size)).foregroundColor(color)
    }
    /// Rounds up to a tidy step for gridlines: 2.044 -> 1.000.
    static func niceStep(_ max: Double, steps: Double = 3) -> Double {
        if max <= 0 { return 1 }
        let raw = max / steps
        let mag = pow(10, floor(log10(raw)))
        return [1, 2, 2.5, 5, 10].map { $0 * mag }.first { $0 >= raw } ?? raw
    }
    static func scaleLabel(_ v: Double) -> String {
        if v == 0 { return "0" }
        if abs(v) >= 1000 { return (v.truncatingRemainder(dividingBy: 1000) == 0 ? "\(Int(v / 1000))" : String(format: "%.1f", v / 1000).replacingOccurrences(of: ".", with: ",")) + "k" }
        return "\(Int(v))"
    }
    /// A bar with a rounded top and a flat foot.
    static func bar(_ rect: CGRect) -> Path {
        let r = min(rect.width / 2, 6, max(rect.height, 0))
        return Path(UIBezierPath(roundedRect: rect, byRoundingCorners: [.topLeft, .topRight], cornerRadii: CGSize(width: r, height: r)).cgPath)
    }
    /// A dark plate behind a label, so a line crossing behind never strikes it through.
    static func plate(_ ctx: GraphicsContext, _ text: GraphicsContext.ResolvedText, at: CGPoint, anchor: UnitPoint, in size: CGSize) {
        let ts = text.measure(in: size)
        let origin = CGPoint(x: at.x - ts.width * anchor.x - 3, y: at.y - ts.height * anchor.y - 1)
        ctx.fill(Path(roundedRect: CGRect(origin: origin, size: CGSize(width: ts.width + 6, height: ts.height + 2)), cornerRadius: 4), with: .color(Color.black.opacity(0.8)))
    }
}

// MARK: Ring

struct RingSegment {
    var value: Double
    var color: Color
}

/// A ring of coloured segments on a faint track, starting at twelve o'clock and running clockwise.
/// Each segment is a share of `total`; when they add up to less (spending as a share of income) the rest
/// of the track stays empty, which is the money that is left. Tap a segment to select it; the others dim.
struct RingChart: View {
    var segments: [RingSegment]
    /// What a full circle stands for; pass the sum of the values for a full ring.
    var total: Double
    @Binding var selected: Int?
    var lineWidth: CGFloat = 22

    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in draw(ctx, size) }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { e in tap(e.location, geo.size) })
        }
    }

    /// Start angle and sweep of every segment, in degrees clockwise from twelve o'clock.
    private func sweeps() -> [(start: Double, sweep: Double)] {
        guard total > 0 else { return [] }
        var at = 0.0
        var out: [(start: Double, sweep: Double)] = []
        for s in segments {
            let full = min(max(s.value / total, 0), 1) * 360
            out.append((start: at, sweep: full))
            at += full
        }
        return out
    }

    private func radius(_ size: CGSize) -> CGFloat { min(size.width, size.height) / 2 - lineWidth / 2 - 12 }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let r = radius(size)
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var track = Path()
        track.addArc(center: c, radius: r, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
        ctx.stroke(track, with: .color(Aura.track), lineWidth: lineWidth)
        for (i, s) in sweeps().enumerated() {
            let sweep = max(s.sweep - 1.6, 0.8)
            var p = Path()
            p.addArc(center: c, radius: r, startAngle: .degrees(s.start - 90), endAngle: .degrees(s.start - 90 + sweep), clockwise: false)
            let dim = selected != nil && selected != i
            let color = segments[i].color
            if !dim {
                // Each segment glows a little in its own colour.
                var g = ctx
                g.addFilter(.blur(radius: 8))
                g.stroke(p, with: .color(color.opacity(selected == i ? 0.6 : 0.3)), lineWidth: lineWidth)
            }
            ctx.stroke(p, with: .color(dim ? color.opacity(0.28) : color), lineWidth: lineWidth)
        }
    }

    private func tap(_ at: CGPoint, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let dx = Double(at.x - c.x), dy = Double(at.y - c.y)
        let dist = CGFloat((dx * dx + dy * dy).squareRoot())
        let r = radius(size)
        // Only the band itself takes the touch; the middle belongs to whatever sits in it.
        if dist < r - lineWidth * 1.2 || dist > r + lineWidth * 1.2 { return }
        var deg = atan2(dy, dx) * 180 / Double.pi + 90
        if deg < 0 { deg += 360 }
        let hit = sweeps().firstIndex { deg >= $0.start && deg < $0.start + $0.sweep }
        selected = (hit == selected) ? nil : hit
    }
}

// MARK: Bars

struct ChartBar: Identifiable {
    var label: String
    var value: Double
    /// A second value makes a pair: money in, then money out.
    var second: Double? = nil
    /// The one in question; it takes the gradient and the rest are quiet.
    var solid = false
    var id: String { label }
}

/// Bars. Tap one to select it (it turns coral); tap it again to clear.
struct BarChart: View {
    var bars: [ChartBar]
    var average: Double? = nil
    var showValues = true
    @Binding var selected: Int?
    var height: CGFloat = 178

    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in draw(ctx, size) }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { e in
                    guard !bars.isEmpty else { return }
                    let i = min(max(Int(e.location.x / geo.size.width * CGFloat(bars.count)), 0), bars.count - 1)
                    selected = (selected == i) ? nil : i
                })
        }
        .frame(height: height)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let n = bars.count
        guard n > 0 else { return }
        let top: CGFloat = showValues ? 22 : 8, base = size.height - 24
        let peak = max(bars.map { max($0.value, $0.second ?? 0) }.max() ?? 0, average ?? 0)
        let scale = peak > 0 ? peak : 1
        func y(_ v: Double) -> CGFloat { base - CGFloat(v / scale) * (base - top) }
        let slot = size.width / CGFloat(n)
        let paired = bars.contains { $0.second != nil }
        let bw: CGFloat = paired ? min(14, slot * 0.28) : min(30, slot * 0.56)

        var baseline = Path()
        baseline.move(to: CGPoint(x: 0, y: base)); baseline.addLine(to: CGPoint(x: size.width, y: base))
        ctx.stroke(baseline, with: .color(Aura.grid), lineWidth: 1)

        if let a = average, a > 0 {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: y(a))); p.addLine(to: CGPoint(x: size.width, y: y(a)))
            ctx.stroke(p, with: .color(Aura.expense), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.01, 5]))
        }
        for (i, b) in bars.enumerated() {
            let cx = CGFloat(i) * slot + slot / 2
            let sel = selected == i
            let bright = b.solid || sel
            if paired {
                let gap: CGFloat = 4, x0 = cx - bw - gap / 2
                let a = CGRect(x: x0, y: y(b.value), width: bw, height: base - y(b.value))
                let c = CGRect(x: x0 + bw + gap, y: y(b.second ?? 0), width: bw, height: base - y(b.second ?? 0))
                ctx.fill(ChartStyle.bar(a), with: .color(Aura.income.opacity(bright ? 1 : 0.43)))
                ctx.fill(ChartStyle.bar(c), with: .color(Aura.expense.opacity(bright ? 1 : 0.43)))
            } else {
                let r = CGRect(x: cx - bw / 2, y: y(b.value), width: bw, height: base - y(b.value))
                if b.value > 0 {
                    if sel {
                        ctx.fill(ChartStyle.bar(r), with: .color(Aura.expense))
                    } else if b.solid {
                        ctx.fill(ChartStyle.bar(r), with: .linearGradient(Gradient(colors: [Aura.accentStart, Aura.accentEnd]),
                                                                           startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)))
                    } else {
                        ctx.fill(ChartStyle.bar(r), with: .color(Aura.rest))
                    }
                }
                if showValues {
                    let t = ctx.resolve(ChartStyle.label(Fmt.chart(b.value), color: bright ? Aura.text : Aura.muted, strong: bright))
                    let at = CGPoint(x: cx, y: r.minY - 5)
                    if average != nil { ChartStyle.plate(ctx, t, at: at, anchor: .bottom, in: size) }
                    ctx.draw(t, at: at, anchor: .bottom)
                }
            }
            ctx.draw(ChartStyle.label(b.label, color: bright ? Aura.text : Aura.muted, strong: bright),
                     at: CGPoint(x: cx, y: size.height - 4), anchor: .bottom)
        }
    }
}

// MARK: Lines

/// Lines. `main` is a round-capped stroke in a left-to-right gradient over a faint wash, `compare` is dotted
/// behind it, `projection` is a dotted coral stroke from the last point of `main` to the right edge.
/// Running totals are drawn as steps because money moves in jumps. `bare` makes it a sparkline.
struct LineChart: View {
    var main: [Double]
    var compare: [Double] = []
    var projection: Double? = nil
    var projectionLabel: String? = nil
    /// Number of x positions; defaults to the longest series.
    var slots: Int = 0
    var stepped = false
    /// Slot index and its label under the axis.
    var xLabels: [(Int, String)] = []
    var showScale = true
    var showDots = false
    var endLabel: String? = nil
    /// No grid, no scale, no labels: just the line.
    var bare = false
    /// The gradient runs from the accent to coral (spending) instead of to blue.
    var warm = false
    var height: CGFloat = 178

    var body: some View {
        Canvas { ctx, size in draw(ctx, size) }.frame(height: height)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        guard !main.isEmpty else { return }
        let count = max(slots, main.count, compare.count, 2)
        let top: CGFloat = bare ? 12 : 20, base: CGFloat = bare ? size.height - 8 : size.height - 24
        let leftPad: CGFloat = bare ? 6 : 4
        let rightPad: CGFloat = bare ? 12 : (showScale ? 34 : 8)
        let lo = min(0, main.min() ?? 0, compare.min() ?? 0)
        let hi = max(main.max() ?? 0, compare.max() ?? 0, projection ?? 0)
        let step = ChartStyle.niceStep(max(hi, -lo))
        let ceiling = max(hi * 1.1, 1), floorV = lo < 0 ? lo * 1.1 : 0
        func x(_ i: Int) -> CGFloat { leftPad + CGFloat(i) / CGFloat(count - 1) * (size.width - leftPad - rightPad) }
        func y(_ v: Double) -> CGFloat { base - CGFloat((v - floorV) / (ceiling - floorV)) * (base - top) }

        if !bare {
            var v = (floorV / step).rounded(.up) * step
            while v <= ceiling {
                var g = Path()
                g.move(to: CGPoint(x: 0, y: y(v))); g.addLine(to: CGPoint(x: size.width - rightPad + 4, y: y(v)))
                ctx.stroke(g, with: .color(Aura.grid), lineWidth: 1)
                if showScale { ctx.draw(ChartStyle.label(ChartStyle.scaleLabel(v)), at: CGPoint(x: size.width, y: y(v)), anchor: .trailing) }
                v += step
            }
        }
        func trace(_ values: [Double]) -> Path {
            var p = Path()
            for (i, val) in values.enumerated() {
                let pt = CGPoint(x: x(i), y: y(val))
                if i == 0 { p.move(to: pt) }
                else if stepped { p.addLine(to: CGPoint(x: pt.x, y: y(values[i - 1]))); p.addLine(to: pt) }
                else { p.addLine(to: pt) }
            }
            return p
        }
        if !compare.isEmpty {
            ctx.stroke(trace(compare), with: .color(Aura.prev), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.01, 6]))
        }
        let last = main.count - 1
        let now = CGPoint(x: x(last), y: y(main[last]))
        if let pr = projection {
            var p = Path()
            p.move(to: now); p.addLine(to: CGPoint(x: x(count - 1), y: y(pr)))
            ctx.stroke(p, with: .color(Aura.expense), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.01, 6]))
            if let l = projectionLabel {
                let t = ctx.resolve(ChartStyle.label(l, color: Aura.expenseInk))
                let at = CGPoint(x: x(count - 1), y: y(pr) - 6)
                ChartStyle.plate(ctx, t, at: at, anchor: .bottomTrailing, in: size)
                ctx.draw(t, at: at, anchor: .bottomTrailing)
            }
        }
        let line = trace(main)
        if !bare && main.count > 1 {
            var area = line
            area.addLine(to: CGPoint(x: now.x, y: base)); area.addLine(to: CGPoint(x: x(0), y: base)); area.closeSubpath()
            ctx.fill(area, with: .linearGradient(Gradient(colors: [Aura.accentStart.opacity(0.24), Aura.accentStart.opacity(0)]),
                                                  startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: base)))
        }
        ctx.stroke(line, with: .linearGradient(Gradient(colors: [Aura.accentStart, warm ? Aura.expense : Aura.accentEnd]),
                                               startPoint: CGPoint(x: x(0), y: 0), endPoint: CGPoint(x: max(now.x, x(0) + 1), y: 0)),
                   style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        if showDots && last > 0 {
            for i in 0..<last {
                ctx.fill(Path(ellipseIn: CGRect(x: x(i) - 2.5, y: y(main[i]) - 2.5, width: 5, height: 5)), with: .color(Aura.text.opacity(0.8)))
            }
        }
        // Now: a white dot with a halo.
        ctx.fill(Path(ellipseIn: CGRect(x: now.x - 10, y: now.y - 10, width: 20, height: 20)), with: .color(Aura.text.opacity(0.18)))
        ctx.fill(Path(ellipseIn: CGRect(x: now.x - 5, y: now.y - 5, width: 10, height: 10)), with: .color(Aura.text))
        if let e = endLabel {
            let t = ctx.resolve(ChartStyle.label(e, color: Aura.text, strong: true, size: 11))
            let at = CGPoint(x: now.x - 2, y: now.y - 12)
            ChartStyle.plate(ctx, t, at: at, anchor: .bottomTrailing, in: size)
            ctx.draw(t, at: at, anchor: .bottomTrailing)
        }
        if !bare {
            for (i, s) in xLabels {
                let anchor: UnitPoint = i == 0 ? .bottomLeading : (i == count - 1 && !showScale ? .bottomTrailing : .bottom)
                ctx.draw(ChartStyle.label(s, color: i == last ? Aura.text : Aura.muted, strong: i == last), at: CGPoint(x: x(i), y: size.height - 4), anchor: anchor)
            }
        }
    }
}

// MARK: Flow

/// Income sources on the left, what they paid for on the right, joined by ribbons as thick as the money.
/// Each ribbon is a soft band in the colour of what it pays for; what was kept is mint.
struct FlowChart: View {
    var data: FlowData
    private var rows: Int { max(data.sources.count, data.targets.count) }
    private var height: CGFloat { rows == 0 ? 80 : max(200, CGFloat(rows) * 32 + CGFloat(rows - 1) * 10 + 24) }

    var body: some View {
        Canvas { ctx, size in draw(ctx, size) }.frame(height: height)
    }

    private func color(_ n: FlowNode) -> Color { n.saved ? Aura.income : Color(hexString: n.color) }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        guard !data.sources.isEmpty || !data.targets.isEmpty else { return }
        let labelW: CGFloat = 104, nodeW: CGFloat = 6, gap: CGFloat = 10, top: CGFloat = 12
        let usable = size.height - 24
        let leftTotal = max(data.sources.reduce(0) { $0 + $1.amount }, 0.01)
        let rightTotal = max(data.targets.reduce(0) { $0 + $1.amount }, 0.01)
        let scaleTotal = max(leftTotal, rightTotal)
        func column(_ nodes: [FlowNode], x: CGFloat) -> [CGRect] {
            let avail = usable - gap * CGFloat(max(nodes.count - 1, 0))
            var yy = top
            return nodes.map { n in
                let h = max(CGFloat(n.amount / scaleTotal) * avail, 4)
                defer { yy += h + gap }
                return CGRect(x: x, y: yy, width: nodeW, height: h)
            }
        }
        let left = column(data.sources, x: labelW), right = column(data.targets, x: size.width - labelW - nodeW)
        let availL = usable - gap * CGFloat(max(left.count - 1, 0)), availR = usable - gap * CGFloat(max(right.count - 1, 0))
        var offL = [CGFloat](repeating: 0, count: left.count), offR = [CGFloat](repeating: 0, count: right.count)
        // Each source feeds every target in proportion to the target's share.
        for (i, s) in data.sources.enumerated() {
            for (j, t) in data.targets.enumerated() {
                let flow = (s.amount / leftTotal) * t.amount * (min(leftTotal, rightTotal) / rightTotal)
                let tl = CGFloat(flow / scaleTotal) * availL, tr = CGFloat(flow / scaleTotal) * availR
                if tl < 0.5 && tr < 0.5 { continue }
                let x0 = left[i].maxX, x1 = right[j].minX, mid = (x0 + x1) / 2
                let y0 = left[i].minY + offL[i], y1 = right[j].minY + offR[j]
                offL[i] += tl; offR[j] += tr
                var p = Path()
                p.move(to: CGPoint(x: x0, y: y0))
                p.addCurve(to: CGPoint(x: x1, y: y1), control1: CGPoint(x: mid, y: y0), control2: CGPoint(x: mid, y: y1))
                p.addLine(to: CGPoint(x: x1, y: y1 + tr))
                p.addCurve(to: CGPoint(x: x0, y: y0 + tl), control1: CGPoint(x: mid, y: y1 + tr), control2: CGPoint(x: mid, y: y0 + tl))
                p.closeSubpath()
                ctx.fill(p, with: .color(color(t).opacity(0.25)))
            }
        }
        // Labels sit at their node's centre but never closer than one row to the previous one.
        func labelYs(_ rects: [CGRect]) -> [CGFloat] {
            let step: CGFloat = 32
            var out: [CGFloat] = []; var prev = -CGFloat.greatestFiniteMagnitude
            for r in rects { let v = max(r.midY, prev + step, top + step / 2); out.append(v); prev = v }
            let maxY = size.height - 12 - step / 2
            if let l = out.last, l > maxY, !out.isEmpty {
                out[out.count - 1] = maxY
                if out.count > 1 { for i in stride(from: out.count - 2, through: 0, by: -1) { out[i] = min(out[i], out[i + 1] - step) } }
            }
            return out
        }
        func node(_ n: FlowNode, _ r: CGRect, _ cy: CGFloat, leftSide: Bool) {
            ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(color(n)))
            let name = Text(n.label).font(.outfitMedium(12.5)).foregroundColor(n.saved ? Aura.income : Aura.text)
            let amount = ChartStyle.label(Fmt.chart(n.amount) + " " + Fmt.currency, size: 11)
            if leftSide {
                ctx.draw(name, at: CGPoint(x: r.minX - 6, y: cy), anchor: .bottomTrailing)
                ctx.draw(amount, at: CGPoint(x: r.minX - 6, y: cy + 1), anchor: .topTrailing)
            } else {
                ctx.draw(name, at: CGPoint(x: r.maxX + 6, y: cy), anchor: .bottomLeading)
                ctx.draw(amount, at: CGPoint(x: r.maxX + 6, y: cy + 1), anchor: .topLeading)
            }
        }
        let ly = labelYs(left), ry = labelYs(right)
        for (i, n) in data.sources.enumerated() { node(n, left[i], ly[i], leftSide: true) }
        for (i, n) in data.targets.enumerated() { node(n, right[i], ry[i], leftSide: false) }
    }
}
