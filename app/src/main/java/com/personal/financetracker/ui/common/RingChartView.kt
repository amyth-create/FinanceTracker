package com.personal.financetracker.ui.common

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.View
import com.personal.financetracker.R
import kotlin.math.atan2
import kotlin.math.hypot

/**
 * A ring of coloured segments on a faint track, starting at twelve o'clock and running clockwise.
 * Each [Segment] is a share of [total]; when the shares add up to less than the total (spending as a
 * share of income) the rest of the track stays empty, which is the money that is left.
 * Tap a segment to select it; the others dim. Tap it again, or call [select] with -1, to clear.
 */
class RingChartView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    data class Segment(val value: Float, val color: Int)

    /** Called with the selected index, or -1 when the selection is cleared. */
    var onSegmentSelected: ((Int) -> Unit)? = null
    var selected = -1
        private set

    private var segments: List<Segment> = emptyList()
    private var total = 0f
    private var progress = 1f
    private var animator: ValueAnimator? = null

    private val stroke = dp(22f)
    private val gapDeg = 1.6f
    private val track = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = stroke; color = context.color(R.color.track) }
    private val arc = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = stroke }
    private val glow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE; strokeWidth = stroke
        maskFilter = BlurMaskFilter(dp(9f), BlurMaskFilter.Blur.NORMAL)
    }
    private val oval = RectF()

    init { setLayerType(LAYER_TYPE_SOFTWARE, null) } // BlurMaskFilter needs a software layer

    /** [total] is what a full circle stands for; pass the sum of the values for a full ring. */
    fun setData(segments: List<Segment>, total: Float) {
        val changed = segments != this.segments || total != this.total
        this.segments = segments; this.total = total
        if (changed) { selected = -1; reveal() } else invalidate()
    }

    fun select(index: Int) {
        val i = if (index in segments.indices) index else -1
        if (i == selected) return
        selected = i; invalidate()
    }

    private fun reveal() {
        animator?.cancel()
        if (!isAttachedToWindow) { progress = 1f; invalidate(); return }
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = Anim.SLOW; interpolator = Anim.decel
            addUpdateListener { progress = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    /** Start angle and sweep of every segment, in degrees clockwise from twelve o'clock. */
    private fun sweeps(): List<Pair<Float, Float>> {
        if (total <= 0f) return emptyList()
        var at = 0f
        return segments.map { s ->
            val full = (s.value / total).coerceIn(0f, 1f) * 360f
            val out = at to full
            at += full
            out
        }
    }

    override fun onDraw(canvas: Canvas) {
        val inset = stroke / 2 + dp(12f) // room for the glow
        oval.set(inset, inset, width - inset, height - inset)
        canvas.drawArc(oval, 0f, 360f, false, track)
        val limit = 360f * progress
        sweeps().forEachIndexed { i, (start, full) ->
            if (start >= limit) return@forEachIndexed
            val sweep = (minOf(start + full, limit) - start - gapDeg).coerceAtLeast(0.8f)
            val dim = selected >= 0 && i != selected
            val color = segments[i].color
            if (!dim) {
                glow.color = color.withAlpha(if (i == selected) 150 else 70)
                canvas.drawArc(oval, start - 90f, sweep, false, glow)
            }
            arc.color = if (dim) color.withAlpha(72) else color
            canvas.drawArc(oval, start - 90f, sweep, false, arc)
        }
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        if (onSegmentSelected == null || segments.isEmpty()) return super.onTouchEvent(e)
        val cx = width / 2f; val cy = height / 2f
        val dist = hypot(e.x - cx, e.y - cy)
        val r = oval.width() / 2
        // Only the band itself takes the touch; the middle belongs to whatever sits in it.
        if (dist < r - stroke * 1.2f || dist > r + stroke * 1.2f) return false
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> return true
            MotionEvent.ACTION_UP -> {
                val deg = ((Math.toDegrees(atan2((e.y - cy).toDouble(), (e.x - cx).toDouble())) + 90.0 + 360.0) % 360.0).toFloat()
                val hit = sweeps().indexOfFirst { (start, full) -> deg >= start && deg < start + full }
                selected = if (hit == selected) -1 else hit
                invalidate(); performClick(); onSegmentSelected?.invoke(selected)
                return true
            }
        }
        return super.onTouchEvent(e)
    }

    override fun performClick(): Boolean { super.performClick(); return true }
}
