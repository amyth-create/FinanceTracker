package com.personal.financetracker.ui.common

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.view.View
import android.widget.TextView
import androidx.core.content.ContextCompat
import com.personal.financetracker.R

fun parseColor(hex: String?, fallback: Int = Color.GRAY): Int =
    try { Color.parseColor(hex) } catch (_: Exception) { fallback }

fun Int.withAlpha(alpha: Int): Int = Color.argb(alpha, Color.red(this), Color.green(this), Color.blue(this))

fun View.dp(value: Float): Float = value * resources.displayMetrics.density
fun View.dpInt(value: Int): Int = (value * resources.displayMetrics.density + 0.5f).toInt()
fun Context.dp(value: Float): Float = value * resources.displayMetrics.density

fun Context.color(res: Int): Int = ContextCompat.getColor(this, res)

/** Tints the round tile behind an emoji with a soft version of the category colour; null for plain glass. */
fun View.tintTile(hex: String?) {
    backgroundTintList = ColorStateList.valueOf(if (hex == null) context.color(R.color.track) else parseColor(hex).withAlpha(64))
}

/** Tints a pill (or any shape background) with a soft version of [colorRes] and sets its text to the colour itself. */
fun TextView.tintPill(colorRes: Int, textRes: Int = colorRes) {
    backgroundTintList = ColorStateList.valueOf(context.color(colorRes).withAlpha(46))
    setTextColor(context.color(textRes))
}

fun View.visible(show: Boolean) { visibility = if (show) View.VISIBLE else View.GONE }

/**
 * Gives a list row the slice of a glass card that matches its place in a group, so a run of rows in a
 * RecyclerView reads as one rounded card.
 */
fun View.groupBackground(first: Boolean, last: Boolean) {
    setBackgroundResource(
        when {
            first && last -> R.drawable.card_single
            first -> R.drawable.card_top
            last -> R.drawable.card_bottom
            else -> R.drawable.card_mid
        }
    )
}

/** Colours a delta label: spending up = bad (coral), spending down = good (mint). */
fun TextView.applyDeltaColor(delta: Double, higherIsGood: Boolean) {
    val ctx = context
    setTextColor(
        when {
            delta > 0 -> ctx.color(if (higherIsGood) R.color.income else R.color.expense_ink)
            delta < 0 -> ctx.color(if (higherIsGood) R.color.expense_ink else R.color.income)
            else -> ctx.color(R.color.text_secondary)
        }
    )
}
