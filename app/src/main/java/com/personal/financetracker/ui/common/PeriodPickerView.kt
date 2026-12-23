package com.personal.financetracker.ui.common

import android.content.Context
import android.graphics.Paint
import android.util.AttributeSet
import android.view.LayoutInflater
import android.widget.LinearLayout
import android.widget.TextView
import com.personal.financetracker.R
import com.personal.financetracker.domain.Granularity
import com.personal.financetracker.domain.Period
import java.time.format.DateTimeFormatter
import java.util.Locale

/**
 * The period, with a way to step through time.
 *
 * Default: the masthead on Home. The month is the headline ("December" with a small "2026"),
 * and two underlined links below it step back and forward ("← November", "January →").
 * `app:compact="true"`: one line for screens that already have a headline ("← November  DECEMBER 2026  January →").
 */
class PeriodPickerView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : LinearLayout(context, attrs) {

    var onPrevious: (() -> Unit)? = null
    var onNext: (() -> Unit)? = null
    var onLabelClick: (() -> Unit)? = null

    private val compact: Boolean
    private val tvLabel: TextView
    private val tvYear: TextView?
    private val btnPrev: TextView
    private val btnNext: TextView

    init {
        val ta = context.obtainStyledAttributes(attrs, R.styleable.PeriodPickerView)
        compact = ta.getBoolean(R.styleable.PeriodPickerView_compact, false)
        ta.recycle()
        orientation = if (compact) HORIZONTAL else VERTICAL
        LayoutInflater.from(context).inflate(if (compact) R.layout.view_period_picker_compact else R.layout.view_period_picker, this, true)
        tvLabel = findViewById(R.id.tv_label)
        tvYear = findViewById(R.id.tv_year)
        btnPrev = findViewById(R.id.btn_prev)
        btnNext = findViewById(R.id.btn_next)
        btnPrev.paintFlags = btnPrev.paintFlags or Paint.UNDERLINE_TEXT_FLAG
        btnNext.paintFlags = btnNext.paintFlags or Paint.UNDERLINE_TEXT_FLAG
        btnPrev.setOnClickListener { onPrevious?.invoke() }
        btnNext.setOnClickListener { onNext?.invoke() }
        tvLabel.setOnClickListener { onLabelClick?.invoke() }
    }

    private var last: Period? = null

    fun bind(period: Period) {
        val prev = last
        last = period
        if (prev != null && prev != period && isAttachedToWindow) {
            // Slide the label in from the side we're moving towards
            val dir = if (period.start > prev.start) 1f else -1f
            tvLabel.animate().cancel()
            tvLabel.translationX = dir * dp(22f); tvLabel.alpha = 0f
            tvLabel.animate().translationX(0f).alpha(1f).setDuration(Anim.NORMAL).setInterpolator(Anim.decel).start()
        }
        if (compact) {
            tvLabel.text = period.label
        } else {
            tvLabel.text = headline(period)
            tvYear?.text = if (period.granularity == Granularity.YEAR) "" else period.year.toString()
        }
        btnPrev.text = "← ${stepName(period.previous(), period)}"
        btnNext.text = "${stepName(period.next(), period)} →"
        btnPrev.contentDescription = context.getString(R.string.previous_period)
        btnNext.contentDescription = context.getString(R.string.next_period)
        // The future is reachable but printed faint and without its underline
        val future = period.next().start > System.currentTimeMillis()
        btnNext.alpha = if (future) 0.4f else 1f
        btnNext.paintFlags = if (future) btnNext.paintFlags and Paint.UNDERLINE_TEXT_FLAG.inv() else btnNext.paintFlags or Paint.UNDERLINE_TEXT_FLAG
    }

    private fun headline(p: Period): String = when (p.granularity) {
        Granularity.MONTH -> p.startDate.format(DateTimeFormatter.ofPattern("MMMM", Locale.getDefault()))
        Granularity.QUARTER -> p.shortLabel
        Granularity.YEAR -> p.year.toString()
    }

    /** "November", or "January 2027" when stepping crosses into another year. */
    private fun stepName(p: Period, from: Period): String {
        val name = headline(p)
        return if (p.granularity != Granularity.YEAR && p.year != from.year) "$name ${p.year}" else name
    }
}
