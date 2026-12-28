import SwiftUI

/// Charts are drawn the way a printed statement would draw them: ink outlines, a diagonal hatch for
/// "the others", solid ink for the one in question, a dotted red line for an average.
enum ChartInk {
    static func label(_ s: String, color: Color = Ink.muted, strong: Bool = false, size: CGFloat = 9.5) -> Text {
        Text(s).font(strong ? .monoSemibold(size) : .mono(size)).foregroundColor(color)
    }

    /// Fills `rect` with a diagonal hatch.
    static func hatch(_ context: GraphicsContext, _ rect: CGRect, color: Color) {
        var c = context
        c.clip(to: Path(rect))
        var p = Path()
        let step: CGFloat = 5
        var x = rect.minX - rect.height
        while x < rect.maxX {
            p.move(to: CGPoint(x: x, y: rect.maxY)); p.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += step
        }
        c.stroke(p, with: .color(color), lineWidth: 1)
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
}

// MARK: Bars

struct InkBar: Identifiable {
    var label: String
    var value: Double
    /// A second value makes a pair: the first outlined, the second solid.
    var second: Double? = nil
    /// The one in question; the rest are hatched.
    var solid = false
    var id: String { label }
}

/// Bars. Tap one to select it (it turns red); tap it again to clear.
struct InkBarChart: View {
    var bars: [InkBar]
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
        let top: CGFloat = showValues ? 20 : 8, base = size.height - 22
        let peak = max(bars.map { max($0.value, $0.second ?? 0) }.max() ?? 0, average ?? 0)
        let scale = peak > 0 ? peak : 1
        func y(_ v: Double) -> CGFloat { base - CGFloat(v / scale) * (base - top) }
        let slot = size.width / CGFloat(n)
        let paired = bars.contains { $0.second != nil }
        let bw = paired ? min(18, slot * 0.3) : min(30, slot * 0.56)

        if let a = average, a > 0 {
            var p = Path(); p.move(to: CGPoint(x: 0, y: y(a))); p.addLine(to: CGPoint(x: size.width, y: y(a)))
            ctx.stroke(p, with: .color(Ink.expense), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.01, 4]))
        }
        for (i, b) in bars.enumerated() {
            let cx = CGFloat(i) * slot + slot / 2
            let sel = selected == i
            let line: Color = sel ? Ink.expense : Ink.ink
            if paired {
                let gap: CGFloat = 3, x0 = cx - bw - gap / 2
                let a = CGRect(x: x0, y: y(b.value), width: bw, height: base - y(b.value))
                let c = CGRect(x: x0 + bw + gap, y: y(b.second ?? 0), width: bw, height: base - y(b.second ?? 0))
                ctx.fill(Path(a), with: .color(Ink.bg)); ctx.stroke(Path(a), with: .color(line), lineWidth: 1)
                ctx.fill(Path(c), with: .color(line))
            } else {
                let r = CGRect(x: cx - bw / 2, y: y(b.value), width: bw, height: base - y(b.value))
                if b.value > 0 {
                    if sel || b.solid { ctx.fill(Path(r), with: .color(line)) }
                    else { ctx.fill(Path(r), with: .color(Ink.bg)); ChartInk.hatch(ctx, r, color: Ink.ink) }
                    ctx.stroke(Path(r), with: .color(line), lineWidth: 1)
                }
                if showValues {
                    // A paper-coloured plate behind the figure, so the average line never strikes it through.
                    let t = ctx.resolve(ChartInk.label(Fmt.chart(b.value), color: (b.solid || sel) ? Ink.ink : Ink.muted))
                    let ts = t.measure(in: size)
                    let at = CGPoint(x: cx, y: r.minY - 5)
                    ctx.fill(Path(CGRect(x: at.x - ts.width / 2 - 2, y: at.y - ts.height, width: ts.width + 4, height: ts.height)), with: .color(Ink.bg))
                    ctx.draw(t, at: at, anchor: .bottom)
                }
            }
            ctx.draw(ChartInk.label(b.label.uppercased(), color: (b.solid || sel) ? Ink.ink : Ink.muted, strong: b.solid || sel),
                     at: CGPoint(x: cx, y: size.height - 4), anchor: .bottom)
        }
        var bl = Path(); bl.move(to: CGPoint(x: 0, y: base)); bl.addLine(to: CGPoint(x: size.width, y: base))
        ctx.stroke(bl, with: .color(Ink.ink), lineWidth: 1)
    }
}

// MARK: Lines

/// Lines. `main` is solid ink, `compare` is dotted behind it, `projection` is a dashed red stroke from the
/// last point of `main` to the right edge. Running totals are drawn as steps because money moves in jumps.
struct InkLineChart: View {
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
    var height: CGFloat = 178

    var body: some View {
        Canvas { ctx, size in draw(ctx, size) }.frame(height: height)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        guard !main.isEmpty else { return }
        let count = max(slots, main.count, compare.count, 2)
        let top: CGFloat = 18, base = size.height - 22
        let rightPad: CGFloat = showScale ? 34 : 6
        let lo = min(0, main.min() ?? 0, compare.min() ?? 0)
        let hi = max(main.max() ?? 0, compare.max() ?? 0, projection ?? 0)
        let step = ChartInk.niceStep(max(hi, -lo))
        let ceiling = max(hi * 1.1, 1), floorV = lo < 0 ? lo * 1.1 : 0
        func x(_ i: Int) -> CGFloat { 4 + CGFloat(i) / CGFloat(count - 1) * (size.width - 4 - rightPad) }
        func y(_ v: Double) -> CGFloat { base - CGFloat((v - floorV) / (ceiling - floorV)) * (base - top) }

        var v = (floorV / step).rounded(.up) * step
        while v <= ceiling {
            var g = Path(); g.move(to: CGPoint(x: 0, y: y(v))); g.addLine(to: CGPoint(x: size.width - rightPad + 4, y: y(v)))
            ctx.stroke(g, with: .color(v == 0 ? Ink.ink : Ink.grid), lineWidth: 1)
            if showScale { ctx.draw(ChartInk.label(ChartInk.scaleLabel(v)), at: CGPoint(x: size.width, y: y(v)), anchor: .trailing) }
            v += step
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
            ctx.stroke(trace(compare), with: .color(Ink.muted), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.01, 4]))
        }
        let last = main.count - 1
        if let pr = projection {
            var p = Path(); p.move(to: CGPoint(x: x(last), y: y(main[last]))); p.addLine(to: CGPoint(x: x(count - 1), y: y(pr)))
            ctx.stroke(p, with: .color(Ink.expense), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            if let l = projectionLabel {
                ctx.draw(ChartInk.label(l, color: Ink.expense), at: CGPoint(x: x(count - 1), y: y(pr) - 5), anchor: .bottomTrailing)
            }
        }
        ctx.stroke(trace(main), with: .color(Ink.ink), style: StrokeStyle(lineWidth: 2, lineJoin: .miter))
        for i in (showDots ? 0 : last)...last {
            let c = CGRect(x: x(i) - 3.5, y: y(main[i]) - 3.5, width: 7, height: 7)
            ctx.fill(Path(ellipseIn: c), with: .color(showDots && i == last ? Ink.ink : Ink.bg))
            ctx.stroke(Path(ellipseIn: c), with: .color(Ink.ink), lineWidth: 1.5)
        }
        if let e = endLabel {
            ctx.draw(ChartInk.label(e, color: Ink.ink, strong: true, size: 10.5), at: CGPoint(x: x(last), y: y(main[last]) - 8), anchor: .bottomTrailing)
        }
        for (i, s) in xLabels {
            let anchor: UnitPoint = i == 0 ? .bottomLeading : (i == count - 1 && !showScale ? .bottomTrailing : .bottom)
            ctx.draw(ChartInk.label(s.uppercased(), color: i == last ? Ink.ink : Ink.muted, strong: i == last), at: CGPoint(x: x(i), y: size.height - 4), anchor: anchor)
        }
    }
}

// MARK: Day strip

/// One thin bar per day. Heights use a square-root scale so one large day (rent) does not flatten the rest.
/// Days with nothing spent and days still to come are short ticks; a triangle marks today. Tap or drag to pick a day.
struct DayStrip: View {
    var amounts: [Double]
    var elapsed: Int
    /// 0-based index of today, or nil when the period is not the current one.
    var today: Int?
    @Binding var selected: Int?

    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in draw(ctx, size) }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                    guard !amounts.isEmpty else { return }
                    selected = min(max(Int(g.location.x / geo.size.width * CGFloat(amounts.count)), 0), amounts.count - 1)
                })
        }
        .frame(height: 70)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let n = amounts.count
        guard n > 0 else { return }
        let base = size.height - 9, gap: CGFloat = 3
        let bw = (size.width - gap * CGFloat(n - 1)) / CGFloat(n)
        let peak = max(amounts.max() ?? 0, 0.01)
        for i in 0..<n {
            let a = amounts[i], future = i >= elapsed
            let h: CGFloat = (a > 0 && !future) ? max(4, CGFloat((a / peak).squareRoot()) * (base - 2)) : 2
            let color: Color = selected == i ? Ink.expense : ((a > 0 && !future) ? Ink.ink : Ink.dotted)
            ctx.fill(Path(CGRect(x: CGFloat(i) * (bw + gap), y: base - h, width: bw, height: h)), with: .color(color))
        }
        ctx.fill(Path(CGRect(x: 0, y: base, width: size.width, height: 1)), with: .color(Ink.ink))
        if let t = today, t >= 0, t < n {
            let cx = CGFloat(t) * (bw + gap) + bw / 2
            var m = Path(); m.move(to: CGPoint(x: cx, y: base + 3)); m.addLine(to: CGPoint(x: cx - 4, y: base + 8)); m.addLine(to: CGPoint(x: cx + 4, y: base + 8)); m.closeSubpath()
            ctx.fill(m, with: .color(Ink.ink))
        }
    }
}

// MARK: Flow

/// Income sources on the left, what they paid for on the right, joined by ribbons as thick as the money.
/// Ink ribbons, as if shaded with the side of a pencil; what was kept is the one green band.
struct FlowChart: View {
    var data: FlowData

    private var rows: Int { max(data.sources.count, data.targets.count) }
    private var height: CGFloat { rows == 0 ? 80 : max(200, CGFloat(rows) * 30 + CGFloat(rows - 1) * 10 + 24) }

    var body: some View {
        Canvas { ctx, size in draw(ctx, size) }.frame(height: height)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        guard !data.sources.isEmpty || !data.targets.isEmpty else { return }
        let labelW: CGFloat = 104, nodeW: CGFloat = 5, gap: CGFloat = 10, top: CGFloat = 12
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
                ctx.fill(p, with: .color(t.saved ? Ink.income.opacity(0.22) : Ink.ink.opacity(0.13)))
            }
        }

        // Labels sit at their node's centre but never closer than one row to the previous one.
        func labelYs(_ rects: [CGRect]) -> [CGFloat] {
            let step: CGFloat = 30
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
            let color = n.saved ? Ink.income : Ink.ink
            ctx.fill(Path(r), with: .color(color))
            let name = Text(n.label).font(.monoMedium(11)).foregroundColor(color)
            let amount = ChartInk.label(Fmt.chart(n.amount), size: 10)
            if leftSide {
                ctx.draw(name, at: CGPoint(x: r.minX - 6, y: cy - 1), anchor: .bottomTrailing)
                ctx.draw(amount, at: CGPoint(x: r.minX - 6, y: cy + 1), anchor: .topTrailing)
            } else {
                ctx.draw(name, at: CGPoint(x: r.maxX + 6, y: cy - 1), anchor: .bottomLeading)
                ctx.draw(amount, at: CGPoint(x: r.maxX + 6, y: cy + 1), anchor: .topLeading)
            }
        }
        let ly = labelYs(left), ry = labelYs(right)
        for (i, n) in data.sources.enumerated() { node(n, left[i], ly[i], leftSide: true) }
        for (i, n) in data.targets.enumerated() { node(n, right[i], ry[i], leftSide: false) }
    }
}
