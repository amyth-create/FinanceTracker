package com.personal.financetracker.ui.common

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.View
import com.personal.financetracker.R
import kotlin.math.sqrt

/**
 * One thin bar per day of the period. Heights use a square-root scale so one large day (rent)
 * does not flatten the rest. Days with nothing spent and days still to come are short ticks;
 * a small triangle under the baseline marks today. Tap or drag to pick a day.
 */
class DayStripView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    /** Called with the 0-based day index, or -1 when the selection is cleared. */
    var onDaySelected: ((Int) -> Unit)? = null

    private var amounts: List<Double> = emptyList()
    private var elapsed = 0
    private var today = -1
    private var selected = -1
    private var progress = 1f
    private var animator: ValueAnimator? = null

    private val ink = context.color(R.color.ink)
    private val faint = context.color(R.color.border_light)
    private val flag = context.color(R.color.expense)
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val marker = Path()

    /** [amounts] has one entry per day of the period; [daysElapsed] days are in the past or today. */
    fun setData(amounts: List<Double>, daysElapsed: Int, todayIndex: Int) {
        val changed = amounts != this.amounts
        this.amounts = amounts; elapsed = daysElapsed; today = todayIndex
        if (changed) { selected = -1; reveal() } else invalidate()
    }

    private fun reveal() {
        animator?.cancel()
        if (!isAttachedToWindow) { progress = 1f; invalidate(); return }
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = Anim.NORMAL
            interpolator = Anim.decel
            addUpdateListener { progress = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    private val markerSpace get() = dp(9f)

    override fun onDraw(canvas: Canvas) {
        val n = amounts.size
        if (n == 0) return
        val base = height - markerSpace
        val gap = dp(3f)
        val bw = (width - gap * (n - 1)) / n
        val max = amounts.maxOrNull()?.takeIf { it > 0 } ?: 1.0
        val top = base - dp(2f)
        for (i in 0 until n) {
            val x = i * (bw + gap)
            val a = amounts[i]
            val future = i >= elapsed
            val h = if (a > 0 && !future) maxOf(dp(4f), (sqrt(a / max) * top).toFloat() * progress) else dp(2f)
            paint.color = when {
                i == selected -> flag
                a > 0 && !future -> ink
                else -> faint
            }
            canvas.drawRect(x, base - h, x + bw, base, paint)
        }
        paint.color = ink
        canvas.drawRect(0f, base, width.toFloat(), base + dp(1f), paint)
        if (today in 0 until n) {
            val cx = today * (bw + gap) + bw / 2
            marker.reset()
            marker.moveTo(cx, base + dp(3f)); marker.lineTo(cx - dp(4f), base + dp(8f)); marker.lineTo(cx + dp(4f), base + dp(8f)); marker.close()
            canvas.drawPath(marker, paint)
        }
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        val n = amounts.size
        if (n == 0) return false
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_MOVE -> {
                parent?.requestDisallowInterceptTouchEvent(e.actionMasked == MotionEvent.ACTION_MOVE)
                val i = (e.x / width * n).toInt().coerceIn(0, n - 1)
                if (i != selected) { selected = i; invalidate(); onDaySelected?.invoke(i) }
                return true
            }
            MotionEvent.ACTION_UP -> { performClick(); return true }
        }
        return super.onTouchEvent(e)
    }

    override fun performClick(): Boolean { super.performClick(); return true }
}
