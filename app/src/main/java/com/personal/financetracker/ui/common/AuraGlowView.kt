package com.personal.financetracker.ui.common

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.Shader
import android.util.AttributeSet
import android.view.View
import com.personal.financetracker.R

/**
 * The light behind a screen: three large, soft blobs of colour (teal top-left, blue right, coral lower
 * middle) on black. Each is a radial gradient shaped like a blurred disc, so nothing needs a real blur
 * and it costs one draw call per blob on every API level.
 *
 * Positions are in a 390-wide design space and scale with the view's width. Put it first in a
 * FrameLayout, behind the content; [strength] dims it for secondary screens.
 */
class AuraGlowView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : View(context, attrs) {

    private class Blob(val cx: Float, val cy: Float, val r: Float, val color: Int, val alpha: Float)

    private val blobs = listOf(
        Blob(40f, 190f, 150f, context.color(R.color.glow_teal), 0.55f),
        Blob(370f, 290f, 140f, context.color(R.color.glow_blue), 0.55f),
        Blob(200f, 440f, 110f, context.color(R.color.glow_coral), 0.34f),
    )
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var shaders: List<RadialGradient> = emptyList()
    private var strength = 1f

    init {
        attrs?.let {
            val ta = context.obtainStyledAttributes(it, R.styleable.AuraGlowView)
            strength = ta.getFloat(R.styleable.AuraGlowView_strength, 1f)
            ta.recycle()
        }
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    private companion object {
        /** How far the blur reaches past the disc's edge, in design units. */
        const val SPREAD = 150f
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        val k = w / 390f
        shaders = blobs.map { b ->
            val radius = (b.r + SPREAD) * k
            val a = b.alpha * strength
            fun c(f: Float) = Color.argb((255 * a * f).toInt().coerceIn(0, 255), Color.red(b.color), Color.green(b.color), Color.blue(b.color))
            val edge = b.r / (b.r + SPREAD)
            // A blurred disc: nearly flat in the middle, half strength at the disc's edge, then a long tail.
            RadialGradient(b.cx * k, b.cy * k, radius,
                intArrayOf(c(0.9f), c(0.78f), c(0.5f), c(0.16f), c(0f)),
                floatArrayOf(0f, edge * 0.55f, edge, edge + (1 - edge) * 0.5f, 1f),
                Shader.TileMode.CLAMP)
        }
    }

    override fun onDraw(canvas: Canvas) {
        val k = width / 390f
        blobs.forEachIndexed { i, b ->
            paint.shader = shaders.getOrNull(i) ?: return
            canvas.drawCircle(b.cx * k, b.cy * k, (b.r + SPREAD) * k, paint)
        }
    }
}
