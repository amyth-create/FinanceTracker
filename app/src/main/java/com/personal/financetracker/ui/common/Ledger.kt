package com.personal.financetracker.ui.common

import androidx.core.content.res.ResourcesCompat
import com.personal.financetracker.R
import com.personal.financetracker.databinding.ItemStatCardBinding
import com.personal.financetracker.databinding.ItemStatTileBinding

/**
 * Fills a line in a card (label on the left, figure on the right). [strong] is for totals;
 * [colorRes] tints the figure; [dotColor] shows a category's colour before the label.
 */
fun ItemStatTileBinding.set(label: CharSequence, value: CharSequence, strong: Boolean = false, colorRes: Int? = null, large: Boolean = false, dotColor: Int? = null) {
    val ctx = root.context
    tvLabel.text = label
    tvValue.text = value
    val face = ResourcesCompat.getFont(ctx, if (strong) R.font.outfit_medium else R.font.outfit)
    tvLabel.typeface = face; tvValue.typeface = face
    val size = if (large) 17f else 14.5f
    tvLabel.textSize = size; tvValue.textSize = size
    tvLabel.setTextColor(ctx.color(if (strong) R.color.text_primary else R.color.text_secondary))
    tvValue.setTextColor(ctx.color(colorRes ?: R.color.text_primary))
    dot.visible(dotColor != null)
    dotColor?.let { dot.backgroundTintList = android.content.res.ColorStateList.valueOf(it) }
}

/** Fills a small card: a label over a figure. */
fun ItemStatCardBinding.set(label: CharSequence, value: CharSequence) {
    tvLabel.text = label
    tvValue.text = value
}
