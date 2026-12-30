package com.personal.financetracker.ui.common

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.util.AttributeSet
import android.view.View
import com.personal.financetracker.R

/** A round-ended bar on a faint track, filled to [fraction] (0..1) of its width: the proportion under a row. */
class RatioBarView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    /** Sets the fill immediately (no animation). */
    var fraction: Float = 0f
        set(v) { field = v.coerceIn(0f, 1f); animator?.cancel(); invalidate() }
    var barColor: Int = context.color(R.color.accent)
        set(v) { field = v; invalidate() }
    var trackColor: Int = context.color(R.color.track)
        set(v) { field = v; invalidate() }

    private var animator: ValueAnimator? = null
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)

    /** Animates the fill from its current value to [target]. */
    fun animateTo(target: Float, delay: Long = 0, duration: Long = Anim.SLOW) {
        animator?.cancel()
        val from = fraction
        val to = target.coerceIn(0f, 1f)
        if (!isAttachedToWindow || from == to) { fraction = to; return }
        animator = ValueAnimator.ofFloat(from, to).apply {
            this.duration = duration
            startDelay = delay
            interpolator = Anim.decel
            addUpdateListener { fractionInternal = it.animatedValue as Float }
            start()
        }
    }

    private var fractionInternal: Float
        get() = fraction
        set(v) { val a = animator; animator = null; fraction = v; animator = a }

    override fun onDraw(canvas: Canvas) {
        val h = height.toFloat(); val w = width.toFloat(); val r = h / 2
        if (trackColor != 0) { paint.color = trackColor; canvas.drawRoundRect(0f, 0f, w, h, r, r, paint) }
        if (fraction > 0f) { paint.color = barColor; canvas.drawRoundRect(0f, 0f, maxOf(w * fraction, h), h, r, r, paint) }
    }
}
