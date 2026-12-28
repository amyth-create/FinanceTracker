package com.personal.financetracker.ui.common

import androidx.core.content.res.ResourcesCompat
import com.personal.financetracker.R
import com.personal.financetracker.databinding.ItemStatTileBinding

/**
 * Fills a ledger line (label, dotted leader, figure). [strong] is for totals; [colorRes] tints the figure.
 */
fun ItemStatTileBinding.set(label: CharSequence, value: CharSequence, strong: Boolean = false, colorRes: Int? = null, large: Boolean = false) {
    val ctx = root.context
    tvLabel.text = label
    tvValue.text = value
    val face = ResourcesCompat.getFont(ctx, if (strong) R.font.mono_semibold else R.font.mono)
    tvLabel.typeface = face; tvValue.typeface = face
    val size = if (large) 15f else 13f
    tvLabel.textSize = size; tvValue.textSize = size
    tvValue.setTextColor(ctx.color(colorRes ?: R.color.text_primary))
}
