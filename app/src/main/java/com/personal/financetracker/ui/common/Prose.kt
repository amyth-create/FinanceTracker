package com.personal.financetracker.ui.common

import android.content.Context
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.UnderlineSpan
import androidx.core.content.res.ResourcesCompat
import com.personal.financetracker.R

/**
 * Builds the sentences the app writes about your money: plain words, figures underlined,
 * and the one thing worth noticing set in coloured italics.
 */
class Prose(private val ctx: Context) {
    private val sb = SpannableStringBuilder()
    private val italic: Typeface? = ResourcesCompat.getFont(ctx, R.font.serif_italic)

    fun text(s: String) = apply { sb.append(s) }

    /** A figure: underlined, so the eye can find the numbers in the sentence. */
    fun figure(s: String) = apply {
        val start = sb.length; sb.append(s)
        sb.setSpan(UnderlineSpan(), start, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
    }

    /** The point of the sentence: italic, red when it is bad news and green when it is good. */
    fun flag(s: String, good: Boolean) = apply {
        val start = sb.length; sb.append(s)
        italic?.let { sb.setSpan(TypefaceSpanCompat(it), start, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE) }
        sb.setSpan(ForegroundColorSpan(ctx.color(if (good) R.color.income else R.color.expense)), start, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
    }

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
 */
fun heroAmount(formatted: String): CharSequence {
    val cut = formatted.lastIndexOfAny(charArrayOf(',', '.')).takeIf { it > 0 && formatted.length - it <= 6 } ?: return formatted
    return SpannableStringBuilder(formatted).apply {
        setSpan(RelativeSizeSpan(0.52f), cut, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
    }
}
