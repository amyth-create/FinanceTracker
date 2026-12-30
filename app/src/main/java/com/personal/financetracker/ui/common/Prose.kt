package com.personal.financetracker.ui.common

import android.content.Context
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import androidx.core.content.res.ResourcesCompat
import com.personal.financetracker.R

/**
 * Builds the sentences the app writes about your money. The words are quiet; the figures are set
 * brighter and a little heavier so the eye finds them, and the one thing worth noticing is coloured.
 */
class Prose(private val ctx: Context) {
    private val sb = SpannableStringBuilder()
    private val medium: Typeface? = ResourcesCompat.getFont(ctx, R.font.outfit_medium)

    fun text(s: String) = apply { sb.append(s) }

    private fun emphasised(s: String, color: Int) = apply {
        val start = sb.length; sb.append(s)
        medium?.let { sb.setSpan(TypefaceSpanCompat(it), start, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE) }
        sb.setSpan(ForegroundColorSpan(color), start, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
    }

    /** A figure: bright, so the numbers stand out of the sentence. */
    fun figure(s: String) = emphasised(s, ctx.color(R.color.text_primary))

    /** The point of the sentence: coral when it is bad news and mint when it is good. */
    fun flag(s: String, good: Boolean) = emphasised(s, ctx.color(if (good) R.color.income else R.color.expense_ink))

    fun build(): CharSequence = sb
}

/** TypefaceSpan(Typeface) needs API 28; this does the same on 26+. */
class TypefaceSpanCompat(private val tf: Typeface) : android.text.style.MetricAffectingSpan() {
    override fun updateDrawState(p: android.text.TextPaint) { p.typeface = tf }
    override fun updateMeasureState(p: android.text.TextPaint) { p.typeface = tf }
}

/**
 * Sets a big figure with its decimals and currency at about half size: "+1.633" large, ",64 €" small.
 * Works on whatever the formatter produced, so it follows the locale's decimal separator.
 * [scale] is the size of the small part; [dimColor] tints it when given.
 */
fun heroAmount(formatted: String, scale: Float = 0.46f, dimColor: Int? = null): CharSequence {
    val cut = formatted.lastIndexOfAny(charArrayOf(',', '.')).takeIf { it > 0 && formatted.length - it <= 6 } ?: return formatted
    return SpannableStringBuilder(formatted).apply {
        setSpan(RelativeSizeSpan(scale), cut, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        dimColor?.let { setSpan(ForegroundColorSpan(it), cut, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE) }
    }
}
