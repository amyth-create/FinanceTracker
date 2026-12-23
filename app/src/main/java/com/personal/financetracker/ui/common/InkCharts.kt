package com.personal.financetracker.ui.common

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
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
 * The charts are drawn the way a printed statement would draw them: ink outlines, a diagonal hatch
 * for "the other months", solid ink for the one in question, a dotted red line for an average.
 * Two small views cover every chart in the app, so they all share one look.
 */
internal class InkPaints(view: View) {
    private val ctx = view.context
    val ink = ctx.color(R.color.ink)
    val paper = ctx.color(R.color.bg)
    val muted = ctx.color(R.color.text_muted)
    val flag = ctx.color(R.color.expense)
    val grid = ctx.color(R.color.grid)
    val d = view.resources.displayMetrics.density
    val sp = view.resources.displayMetrics.scaledDensity

    val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = d; color = ink }
    val label = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = ResourcesCompat.getFont(ctx, R.font.mono); textSize = 9.5f * sp; textAlign = Paint.Align.CENTER
        fontFeatureSettings = "tnum"
    }
    private val medium = ResourcesCompat.getFont(ctx, R.font.mono_medium)
    private val regular = ResourcesCompat.getFont(ctx, R.font.mono)
    val halo = Paint(label).apply { style = Paint.Style.STROKE; strokeWidth = 4 * d; color = paper; strokeJoin = Paint.Join.ROUND }
    val hatch: Paint by lazy {
        val s = (5 * d).toInt().coerceAtLeast(4)
        val bmp = Bitmap.createBitmap(s, s, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = ink; strokeWidth = d; style = Paint.Style.STROKE }
        val f = s.toFloat()
        c.drawLine(0f, f, f, 0f, p); c.drawLine(-f / 2, f / 2, f / 2, -f / 2, p); c.drawLine(f / 2, f * 1.5f, f * 1.5f, f / 2, p)
        Paint(Paint.ANTI_ALIAS_FLAG).apply { shader = BitmapShader(bmp, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT) }
    }

    /** Text with a paper-coloured halo, so a line crossing behind it never strikes it through. */
    fun text(c: Canvas, s: String, x: Float, y: Float, color: Int, align: Paint.Align = Paint.Align.CENTER, strong: Boolean = false, withHalo: Boolean = false) {
        label.textAlign = align; halo.textAlign = align
        label.typeface = if (strong) medium else regular; halo.typeface = label.typeface
        label.color = color
        if (withHalo) c.drawText(s, x, y, halo)
        c.drawText(s, x, y, label)
    }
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
 * Bars. Each [Bar] has one value, or two for a pair (outlined first, solid second).
 * A bar marked [Bar.solid] is the one in question; the rest are hatched. Tap a bar to select it.
 */
class InkBarChartView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    data class Bar(val label: String, val value: Float, val second: Float? = null, val solid: Boolean = false)

    var bars: List<Bar> = emptyList()
        set(v) { val changed = v != field; field = v; if (changed) { selected = -1; reveal() } else invalidate() }
    /** Drawn as a dotted red line behind the bars. */
    var average: Float? = null
        set(v) { field = v; invalidate() }
    var showValues = true
    var valueFormatter: (Float) -> String = { it.toInt().toString() }
    /** Index of the tapped bar, or -1 when the selection is cleared by tapping it again. */
    var onBarSelected: ((Int) -> Unit)? = null
    var selected = -1
        private set

    private val p = InkPaints(this)
    private var progress = 1f
    private var animator: ValueAnimator? = null
    private val dots = DashPathEffect(floatArrayOf(p.d, 4 * p.d), 0f)
    private val path = Path()

    private fun reveal() {
        animator?.cancel()
        if (!isAttachedToWindow) { progress = 1f; invalidate(); return }
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = Anim.NORMAL; interpolator = Anim.decel
            addUpdateListener { progress = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    override fun onDraw(canvas: Canvas) {
        val n = bars.size
        if (n == 0) return
        val d = p.d
        val top = if (showValues) 20 * d else 8 * d
        val base = height - 22 * d
        val max = maxOf(bars.maxOf { maxOf(it.value, it.second ?: 0f) }, average ?: 0f).takeIf { it > 0 } ?: 1f
        fun y(v: Float) = base - (v / max) * (base - top) * progress
        val slot = width.toFloat() / n
        val paired = bars.any { it.second != null }
        val bw = if (paired) minOf(18 * d, slot * 0.3f) else minOf(30 * d, slot * 0.56f)

        average?.takeIf { it > 0 }?.let { a ->
            p.stroke.color = p.flag; p.stroke.strokeWidth = 1.5f * d; p.stroke.pathEffect = dots; p.stroke.strokeCap = Paint.Cap.ROUND
            path.reset(); path.moveTo(0f, y(a)); path.lineTo(width.toFloat(), y(a)); canvas.drawPath(path, p.stroke)
            p.stroke.pathEffect = null; p.stroke.strokeCap = Paint.Cap.BUTT; p.stroke.strokeWidth = d; p.stroke.color = p.ink
        }
        bars.forEachIndexed { i, b ->
            val cx = i * slot + slot / 2
            val sel = i == selected
            if (paired) {
                val gap = 3 * d; val x0 = cx - bw - gap / 2
                p.fill.color = p.paper; canvas.drawRect(x0, y(b.value), x0 + bw, base, p.fill)
                p.stroke.color = if (sel) p.flag else p.ink; canvas.drawRect(x0, y(b.value), x0 + bw, base, p.stroke)
                p.fill.color = if (sel) p.flag else p.ink; canvas.drawRect(x0 + bw + gap, y(b.second ?: 0f), x0 + 2 * bw + gap, base, p.fill)
            } else {
                val l = cx - bw / 2; val t = y(b.value)
                if (b.value > 0) {
                    when {
                        sel -> { p.fill.color = p.flag; canvas.drawRect(l, t, l + bw, base, p.fill) }
                        b.solid -> { p.fill.color = p.ink; canvas.drawRect(l, t, l + bw, base, p.fill) }
                        else -> { p.fill.color = p.paper; canvas.drawRect(l, t, l + bw, base, p.fill); canvas.drawRect(l, t, l + bw, base, p.hatch) }
                    }
                    p.stroke.color = if (sel) p.flag else p.ink; canvas.drawRect(l, t, l + bw, base, p.stroke)
                }
                if (showValues) p.text(canvas, valueFormatter(b.value), cx, t - 6 * d, if (b.solid || sel) p.ink else p.muted, withHalo = true)
            }
            p.text(canvas, b.label.uppercase(), cx, height - 6 * d, if (b.solid || sel) p.ink else p.muted, strong = b.solid || sel)
        }
        p.stroke.color = p.ink
        canvas.drawLine(0f, base, width.toFloat(), base, p.stroke)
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
 * Lines. [main] is solid ink; [compare] is dotted behind it; [projection] is a red dashed stroke from the
 * last point of [main] to the right edge. X positions are slot indexes out of [slots] (days, or periods).
 */
class InkLineChartView @JvmOverloads constructor(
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
    /** A hollow dot on every point of [main] (for a handful of points). */
    var showDots = false
    /** Printed above the last point of [main]. */
    var endLabel: String? = null
    var projectionLabel: String? = null
    var onPointSelected: ((Int) -> Unit)? = null

    private val p = InkPaints(this)
    private var progress = 1f
    private var animator: ValueAnimator? = null
    private val dots = DashPathEffect(floatArrayOf(p.d, 4 * p.d), 0f)
    private val dashes = DashPathEffect(floatArrayOf(5 * p.d, 4 * p.d), 0f)
    private val path = Path()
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
    private fun rightPad() = if (showScale) 34 * p.d else 6 * p.d
    private fun xOf(i: Int) = 4 * p.d + i.toFloat() / (count() - 1) * (width - 4 * p.d - rightPad())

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
        val top = 18 * d; val base = height - 22 * d
        val lo = minOf(0f, main.minOrNull() ?: 0f, compare.minOrNull() ?: 0f)
        val hi = maxOf(main.maxOrNull() ?: 0f, compare.maxOrNull() ?: 0f, projection ?: 0f)
        // Gridlines on tidy values; the plot itself only leaves a little headroom above the highest point.
        val step = niceScale(maxOf(hi, -lo)).second
        val ceiling = maxOf(hi * 1.1f, 1f)
        val floor = if (lo < 0f) lo * 1.1f else 0f
        fun y(v: Float) = base - (v - floor) / (ceiling - floor) * (base - top)

        // scale
        var v = kotlin.math.ceil(floor / step) * step
        while (v <= ceiling) {
            p.stroke.color = if (v == 0f) p.ink else p.grid
            canvas.drawLine(0f, y(v), width - rightPad() + 4 * d, y(v), p.stroke)
            if (showScale) p.text(canvas, scaleFormatter(v), width.toFloat(), y(v) + 3 * d, p.muted, Paint.Align.RIGHT)
            v += step
        }
        p.stroke.color = p.ink

        // comparison, dotted
        if (compare.isNotEmpty()) {
            trace(compare, ::y)
            p.stroke.color = p.muted; p.stroke.strokeWidth = 1.5f * d; p.stroke.pathEffect = dots; p.stroke.strokeCap = Paint.Cap.ROUND
            canvas.drawPath(path, p.stroke)
            p.stroke.strokeCap = Paint.Cap.BUTT
        }
        val last = main.size - 1
        // projection, dashed red
        projection?.let { pr ->
            p.stroke.color = p.flag; p.stroke.strokeWidth = 1.5f * d; p.stroke.pathEffect = dashes
            path.reset(); path.moveTo(xOf(last), y(main[last])); path.lineTo(xOf(count() - 1), y(pr)); canvas.drawPath(path, p.stroke)
            projectionLabel?.let { p.text(canvas, it, xOf(count() - 1), y(pr) - 7 * d, p.flag, Paint.Align.RIGHT, withHalo = true) }
        }
        // main, drawn left to right
        p.stroke.pathEffect = null; p.stroke.color = p.ink; p.stroke.strokeWidth = 2 * d
        val shown = (main.size * progress).toInt().coerceIn(1, main.size)
        trace(main, ::y, shown); canvas.drawPath(path, p.stroke)
        p.stroke.strokeWidth = 1.5f * d
        if (progress >= 1f) {
            val from = if (showDots) 0 else last
            for (i in from..last) {
                val solid = showDots && i == last
                p.fill.color = if (solid) p.ink else p.paper
                canvas.drawCircle(xOf(i), y(main[i]), 3.5f * d, p.fill); canvas.drawCircle(xOf(i), y(main[i]), 3.5f * d, p.stroke)
            }
            endLabel?.let { p.text(canvas, it, xOf(last), y(main[last]) - 10 * d, p.ink, Paint.Align.RIGHT, strong = true, withHalo = true) }
        }
        if (selected in main.indices) {
            p.stroke.color = p.flag; p.stroke.strokeWidth = d
            canvas.drawLine(xOf(selected), top, xOf(selected), base, p.stroke)
            p.fill.color = p.flag; canvas.drawCircle(xOf(selected), y(main[selected]), 3.5f * d, p.fill)
        }
        p.stroke.color = p.ink; p.stroke.strokeWidth = d

        xLabels.forEach { (i, s) ->
            val align = when (i) { 0 -> Paint.Align.LEFT; count() - 1 -> if (showScale) Paint.Align.CENTER else Paint.Align.RIGHT; else -> Paint.Align.CENTER }
            p.text(canvas, s.uppercase(), xOf(i), height - 6 * d, if (i == last) p.ink else p.muted, align, strong = i == last)
        }
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        if (onPointSelected == null || main.isEmpty()) return super.onTouchEvent(e)
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_MOVE -> {
                parent?.requestDisallowInterceptTouchEvent(e.actionMasked == MotionEvent.ACTION_MOVE)
                val f = (e.x - 4 * p.d) / (width - 4 * p.d - rightPad())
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
