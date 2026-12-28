package com.personal.financetracker.ui.common

import android.content.Context
import android.util.AttributeSet
import android.view.Gravity
import android.view.LayoutInflater
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.TextView
import com.personal.financetracker.R
import com.personal.financetracker.domain.Period

/**
 * The period in a glass capsule, with a way to step through time: ( ‹  December 2026  › ).
 * Tapping the label is left to the screen (Reports uses it to switch month / quarter / year).
 */
class PeriodPickerView @JvmOverloads constructor(
    context: Context, attrs: AttributeSet? = null
) : LinearLayout(context, attrs) {

    var onPrevious: (() -> Unit)? = null
    var onNext: (() -> Unit)? = null
    var onLabelClick: (() -> Unit)? = null

    private val tvLabel: TextView
    private val btnPrev: ImageButton
    private val btnNext: ImageButton

    init {
        orientation = HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setBackgroundResource(R.drawable.glass_pill)
        setPadding(dpInt(2), 0, dpInt(2), 0)
        LayoutInflater.from(context).inflate(R.layout.view_period_picker, this, true)
        tvLabel = findViewById(R.id.tv_label)
        btnPrev = findViewById(R.id.btn_prev)
        btnNext = findViewById(R.id.btn_next)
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
        tvLabel.text = period.label
        // The future is reachable but dimmed
        btnNext.alpha = if (period.next().start > System.currentTimeMillis()) 0.3f else 1f
    }
}
