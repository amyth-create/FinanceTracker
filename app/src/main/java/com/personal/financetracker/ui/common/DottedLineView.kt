package com.personal.financetracker.ui.common

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.util.AttributeSet
import android.view.View
import com.personal.financetracker.R

/**
 * A dotted hairline: the rule between rows and the leader between a label and its figure.
 * Drawn as round dots (not a dashed shape drawable, which renders solid under hardware acceleration).
 */
class DottedLineView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = context.color(R.color.border_light) }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val h = if (MeasureSpec.getMode(heightMeasureSpec) == MeasureSpec.EXACTLY) MeasureSpec.getSize(heightMeasureSpec) else dpInt(1)
        setMeasuredDimension(getDefaultSize(suggestedMinimumWidth, widthMeasureSpec), h)
    }

    override fun onDraw(canvas: Canvas) {
        val r = dp(0.6f); val step = dp(3f); val y = height - r
        var x = r
        while (x < width) { canvas.drawCircle(x, y, r, paint); x += step }
    }
}
