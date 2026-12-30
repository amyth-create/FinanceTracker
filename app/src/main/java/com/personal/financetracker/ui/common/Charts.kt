package com.personal.financetracker.ui.common

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.View
import androidx.core.content.res.ResourcesCompat
import com.personal.financetracker.R
import kotlin.math.ceil
import kotlin.math.log10
import kotlin.math.pow

/**
 * Two small views draw every chart in the app, so they share one look: rounded bars and round-capped
 * lines in the accent gradient, quiet white for "the other months", coral for an average, a projection
 * or a selection, and a white dot with a halo on the point that is now.
 */
internal class ChartPaints(view: View) {
    private val ctx = view.context
    val text = ctx.color(R.color.text_primary)
    val muted = ctx.color(R.color.text_muted)
    val flag = ctx.color(R.color.expense)
    val flagInk = ctx.color(R.color.expense_ink)
    val income = ctx.color(R.color.income)
    val rest = ctx.color(R.color.series_rest)
    val prev = ctx.color(R.color.series_prev)
    val grid = ctx.color(R.color.grid)
    val start = ctx.color(R.color.accent_start)
    val end = ctx.color(R.color.accent_end)
    val d = view.resources.displayMetrics.density
    val sp = view.resources.displayMetrics.scaledDensity

    val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = d; color = grid }
    private val regular = ResourcesCompat.getFont(ctx, R.font.outfit)
    private val medium = ResourcesCompat.getFont(ctx, R.font.outfit_medium)
    val label = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = regular; textSize = 10.5f * sp; textAlign = Paint.Align.CENTER; fontFeatureSettings = "tnum"
    }
    private val halo = Paint(label).apply { style = Paint.Style.STROKE; strokeWidth = 5 * d; strokeJoin = Paint.Join.ROUND; color = ctx.color(R.color.bg).withAlpha(215) }

    /** Text; [withHalo] puts a dark edge around it so a line crossing behind never strikes it through. */
    fun text(c: Canvas, s: String, x: Float, y: Float, color: Int, align: Paint.Align = Paint.Align.CENTER, strong: Boolean = false, withHalo: Boolean = false) {
        label.textAlign = align; halo.textAlign = align
        label.typeface = if (strong) medium else regular; halo.typeface = label.typeface
        label.color = color
        if (withHalo) c.drawText(s, x, y, halo)
        c.drawText(s, x, y, label)
    }

    /** A paint's alpha multiplies with its shader, so make it opaque before setting one. */
    fun Paint.shade(shader: android.graphics.Shader) { color = text; this.shader = shader }
}

/** Rounds [max] up to a tidy axis ceiling and returns (ceiling, step): 2.044 -> (3.000, 1.000). */
internal fun niceScale(max: Float, steps: Int = 3): Pair<Float, Float> {
    if (max <= 0f) return 1f to 1f
    val raw = max / steps
    val mag = 10.0.pow(kotlin.math.floor(log10(raw.toDouble()))).toFloat()
    val step = listOf(1f, 2f, 2.5f, 5f, 10f).map { it * mag }.first { it >= raw }
    return ceil(max / step) * step to step
}

/**
 * Bars. Each [Bar] has one value, or two for a pair (money in, then money out).
 * A bar marked [Bar.solid] is the one in question and takes the gradient; the rest are quiet.
 * Tap a bar to select it.
 */
class BarChartView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    data class Bar(val label: String, val value: Float, val second: Float? = null, val solid: Boolean = false)

    var bars: List<Bar> = emptyList()
        set(v) { val changed = v != field; field = v; if (changed) { selected = -1; reveal() } else invalidate() }
    /** Drawn as a dotted coral line behind the bars. */
    var average: Float? = null
        set(v) { field = v; invalidate() }
    var showValues = true
    var valueFormatter: (Float) -> String = { it.toInt().toString() }
    /** Index of the tapped bar, or -1 when the selection is cleared by tapping it again. */
    var onBarSelected: ((Int) -> Unit)? = null
    var selected = -1
        private set

    private val p = ChartPaints(this)
    private var progress = 1f
    private var animator: ValueAnimator? = null
    private val dots = DashPathEffect(floatArrayOf(p.d, 5 * p.d), 0f)
    private val path = Path()
    private val rect = RectF()

    private fun reveal() {
        animator?.cancel()
        if (!isAttachedToWindow) { progress = 1f; invalidate(); return }
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = Anim.NORMAL; interpolator = Anim.decel
            addUpdateListener { progress = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    /** A bar with a rounded top and a flat foot. */
    private fun bar(c: Canvas, l: Float, t: Float, r: Float, b: Float, paint: Paint) {
        val rad = minOf((r - l) / 2, 6 * p.d, (b - t).coerceAtLeast(0f))
        rect.set(l, t, r, b)
        path.reset()
        path.addRoundRect(rect, floatArrayOf(rad, rad, rad, rad, 0f, 0f, 0f, 0f), Path.Direction.CW)
        c.drawPath(path, paint)
    }

    override fun onDraw(canvas: Canvas) {
        val n = bars.size
        if (n == 0) return
        val d = p.d
        val top = if (showValues) 22 * d else 8 * d
        val base = height - 24 * d
        val max = maxOf(bars.maxOf { maxOf(it.value, it.second ?: 0f) }, average ?: 0f).takeIf { it > 0 } ?: 1f
        fun y(v: Float) = base - (v / max) * (base - top) * progress
        val slot = width.toFloat() / n
        val paired = bars.any { it.second != null }
        val bw = if (paired) minOf(14 * d, slot * 0.28f) else minOf(30 * d, slot * 0.56f)

        p.stroke.color = p.grid; p.stroke.strokeWidth = d; p.stroke.pathEffect = null
        canvas.drawLine(0f, base, width.toFloat(), base, p.stroke)

        average?.takeIf { it > 0 }?.let { a ->
            p.stroke.color = p.flag; p.stroke.strokeWidth = 2f * d; p.stroke.pathEffect = dots; p.stroke.strokeCap = Paint.Cap.ROUND
            path.reset(); path.moveTo(0f, y(a)); path.lineTo(width.toFloat(), y(a)); canvas.drawPath(path, p.stroke)
            p.stroke.pathEffect = null; p.stroke.strokeCap = Paint.Cap.BUTT
        }
        bars.forEachIndexed { i, b ->
            val cx = i * slot + slot / 2
            val sel = i == selected
            val bright = b.solid || sel
            p.fill.shader = null
            if (paired) {
                val gap = 4 * d; val x0 = cx - bw - gap / 2
                p.fill.color = if (bright) p.income else p.income.withAlpha(110)
                bar(canvas, x0, y(b.value), x0 + bw, base, p.fill)
                p.fill.color = if (bright) p.flag else p.flag.withAlpha(110)
                bar(canvas, x0 + bw + gap, y(b.second ?: 0f), x0 + 2 * bw + gap, base, p.fill)
            } else {
                val l = cx - bw / 2; val t = y(b.value)
                if (b.value > 0) {
                    when {
                        sel -> p.fill.color = p.flag
                        b.solid -> with(p) { fill.shade(LinearGradient(0f, t, 0f, base, start, end, Shader.TileMode.CLAMP)) }
                        else -> p.fill.color = p.rest
                    }
                    bar(canvas, l, t, l + bw, base, p.fill)
                    p.fill.shader = null
                }
                if (showValues) p.text(canvas, valueFormatter(b.value), cx, t - 7 * d, if (bright) p.text else p.muted, strong = bright, withHalo = average != null)
            }
            p.text(canvas, b.label, cx, height - 7 * d, if (bright) p.text else p.muted, strong = bright)
        }
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        if (onBarSelected == null || bars.isEmpty()) return super.onTouchEvent(e)
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> return true
            MotionEvent.ACTION_UP -> {
                val i = (e.x / width * bars.size).toInt().coerceIn(0, bars.size - 1)
                selected = if (i == selected) -1 else i
                invalidate(); performClick(); onBarSelected?.invoke(selected)
                return true
            }
        }
        return super.onTouchEvent(e)
    }

    override fun performClick(): Boolean { super.performClick(); return true }
}

/**
 * Lines. [main] is a round-capped stroke in a left-to-right gradient with a faint wash under it;
 * [compare] is dotted behind it; [projection] is a dotted coral stroke from the last point of [main]
 * to the right edge. X positions are slot indexes out of [slots] (days, or periods).
 * Set [bare] for a sparkline: no grid, no scale, no labels, just the line.
 */
class LineChartView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    var main: List<Float> = emptyList()
        set(v) { val changed = v != field; field = v; if (changed) reveal() else invalidate() }
    var compare: List<Float> = emptyList()
        set(v) { field = v; invalidate() }
    /** Value reached at the last slot if things carry on; null for none. */
    var projection: Float? = null
        set(v) { field = v; invalidate() }
    /** Number of x positions; defaults to the longest series. */
    var slots = 0
    /** Stair-step lines for running totals (money arrives in jumps); straight segments otherwise. */
    var stepped = false
    /** Slot index to label, drawn under the axis. */
    var xLabels: List<Pair<Int, String>> = emptyList()
    /** Draw gridlines with their values at the right edge. */
    var showScale = true
    var scaleFormatter: (Float) -> String = { it.toInt().toString() }
    /** A dot on every point of [main] (for a handful of points). */
    var showDots = false
    /** Printed above the last point of [main]. */
    var endLabel: String? = null
    var projectionLabel: String? = null
    var onPointSelected: ((Int) -> Unit)? = null
    /** Sparkline mode. */
    var bare = false
    /** The line's gradient runs from the accent to this colour: coral for spending, blue otherwise. */
    var warm = false

    private val p = ChartPaints(this)
    private var progress = 1f
    private var animator: ValueAnimator? = null
    private val dots = DashPathEffect(floatArrayOf(p.d, 6 * p.d), 0f)
    private val path = Path()
    private val area = Path()
    private var selected = -1

    private fun reveal() {
        selected = -1
        animator?.cancel()
        if (!isAttachedToWindow) { progress = 1f; invalidate(); return }
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = Anim.SLOW; interpolator = Anim.decel
            addUpdateListener { progress = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    private fun count() = maxOf(slots, main.size, compare.size, 2)
    private fun leftPad() = (if (bare) 6 else 4) * p.d
    private fun rightPad() = if (bare) 12 * p.d else if (showScale) 34 * p.d else 8 * p.d
    private fun xOf(i: Int) = leftPad() + i.toFloat() / (count() - 1) * (width - leftPad() - rightPad())

    private fun trace(values: List<Float>, y: (Float) -> Float, upTo: Int = values.size) {
        path.reset()
        for (i in 0 until minOf(upTo, values.size)) {
            val x = xOf(i); val yy = y(values[i])
            if (i == 0) path.moveTo(x, yy) else if (stepped) { path.lineTo(x, y(values[i - 1])); path.lineTo(x, yy) } else path.lineTo(x, yy)
        }
    }

    override fun onDraw(canvas: Canvas) {
        if (main.isEmpty()) return
        val d = p.d
        val top = if (bare) 12 * d else 20 * d
        val base = if (bare) height - 8 * d else height - 24 * d
        val lo = minOf(0f, main.minOrNull() ?: 0f, compare.minOrNull() ?: 0f)
        val hi = maxOf(main.maxOrNull() ?: 0f, compare.maxOrNull() ?: 0f, projection ?: 0f)
        // Gridlines on tidy values; the plot itself only leaves a little headroom above the highest point.
        val step = niceScale(maxOf(hi, -lo)).second
        val ceiling = maxOf(hi * 1.1f, 1f)
        val floor = if (lo < 0f) lo * 1.1f else 0f
        fun y(v: Float) = base - (v - floor) / (ceiling - floor) * (base - top)

        if (!bare) {
            var v = kotlin.math.ceil(floor / step) * step
            p.stroke.color = p.grid; p.stroke.strokeWidth = d; p.stroke.pathEffect = null; p.stroke.shader = null
            while (v <= ceiling) {
                canvas.drawLine(0f, y(v), width - rightPad() + 4 * d, y(v), p.stroke)
                if (showScale) p.text(canvas, scaleFormatter(v), width.toFloat(), y(v) + 3.5f * d, p.muted, Paint.Align.RIGHT)
                v += step
            }
        }
        p.stroke.strokeCap = Paint.Cap.ROUND; p.stroke.strokeJoin = Paint.Join.ROUND

        // comparison, dotted
        if (compare.isNotEmpty()) {
            trace(compare, ::y)
            p.stroke.color = p.prev; p.stroke.strokeWidth = 2f * d; p.stroke.pathEffect = dots
            canvas.drawPath(path, p.stroke)
        }
        val last = main.size - 1
        // projection, dotted coral
        projection?.let { pr ->
            p.stroke.color = p.flag; p.stroke.strokeWidth = 2.5f * d; p.stroke.pathEffect = dots
            path.reset(); path.moveTo(xOf(last), y(main[last])); path.lineTo(xOf(count() - 1), y(pr)); canvas.drawPath(path, p.stroke)
            projectionLabel?.let { p.text(canvas, it, xOf(count() - 1), y(pr) - 8 * d, p.flagInk, Paint.Align.RIGHT, withHalo = true) }
        }
        // main, drawn left to right, with a wash under it
        p.stroke.pathEffect = null
        val shown = (main.size * progress).toInt().coerceIn(1, main.size)
        trace(main, ::y, shown)
        val endX = xOf(shown - 1)
        if (!bare && shown > 1) {
            area.set(path); area.lineTo(endX, base); area.lineTo(xOf(0), base); area.close()
            with(p) { fill.shade(LinearGradient(0f, top, 0f, base, start.withAlpha(60), start.withAlpha(0), Shader.TileMode.CLAMP)) }
            canvas.drawPath(area, p.fill)
            p.fill.shader = null
        }
        with(p) { stroke.shade(LinearGradient(xOf(0), 0f, maxOf(xOf(last), xOf(0) + 1f), 0f, start, if (warm) flag else end, Shader.TileMode.CLAMP)) }
        p.stroke.strokeWidth = 3f * d
        canvas.drawPath(path, p.stroke)
        p.stroke.shader = null

        if (progress >= 1f) {
            if (showDots) for (i in 0 until last) {
                p.fill.color = p.text.withAlpha(200); canvas.drawCircle(xOf(i), y(main[i]), 2.5f * d, p.fill)
            }
            // now: a white dot with a halo
            p.fill.color = p.text.withAlpha(46); canvas.drawCircle(xOf(last), y(main[last]), 10 * d, p.fill)
            p.fill.color = p.text; canvas.drawCircle(xOf(last), y(main[last]), 5 * d, p.fill)
            endLabel?.let { p.text(canvas, it, xOf(last) - 2 * d, y(main[last]) - 14 * d, p.text, Paint.Align.RIGHT, strong = true, withHalo = true) }
        }
        if (selected in main.indices) {
            p.stroke.color = p.flag; p.stroke.strokeWidth = d
            canvas.drawLine(xOf(selected), top, xOf(selected), base, p.stroke)
            p.fill.color = p.flag; canvas.drawCircle(xOf(selected), y(main[selected]), 4.5f * d, p.fill)
        }
        p.stroke.strokeCap = Paint.Cap.BUTT

        if (!bare) xLabels.forEach { (i, s) ->
            val align = when (i) { 0 -> Paint.Align.LEFT; count() - 1 -> if (showScale) Paint.Align.CENTER else Paint.Align.RIGHT; else -> Paint.Align.CENTER }
            p.text(canvas, s, xOf(i), height - 7 * d, if (i == last) p.text else p.muted, align, strong = i == last)
        }
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        if (onPointSelected == null || main.isEmpty()) return super.onTouchEvent(e)
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_MOVE -> {
                parent?.requestDisallowInterceptTouchEvent(e.actionMasked == MotionEvent.ACTION_MOVE)
                val f = (e.x - leftPad()) / (width - leftPad() - rightPad())
                val i = Math.round(f * (count() - 1)).coerceIn(0, main.size - 1)
                if (i != selected) { selected = i; invalidate(); onPointSelected?.invoke(i) }
                return true
            }
            MotionEvent.ACTION_UP -> { performClick(); return true }
        }
        return super.onTouchEvent(e)
    }

    override fun performClick(): Boolean { super.performClick(); return true }
}
