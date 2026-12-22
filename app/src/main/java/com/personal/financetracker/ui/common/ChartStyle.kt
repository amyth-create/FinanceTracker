package com.personal.financetracker.ui.common

import android.content.Context
import android.graphics.Typeface
import androidx.core.content.res.ResourcesCompat
import com.github.mikephil.charting.charts.BarChart
import com.github.mikephil.charting.charts.BarLineChartBase
import com.github.mikephil.charting.charts.LineChart
import com.github.mikephil.charting.components.XAxis
import com.github.mikephil.charting.formatter.ValueFormatter
import com.personal.financetracker.R
import com.personal.financetracker.util.Formatters

object ChartStyle {

    /** The UI face, for chart labels drawn outside the view system. */
    fun face(ctx: Context): Typeface? = ResourcesCompat.getFont(ctx, R.font.inter_medium)

    val compactCurrency = object : ValueFormatter() {
        override fun getFormattedValue(value: Float): String =
            if (value == 0f) "0" else Formatters.formatCompact(value.toDouble())
    }

    fun <T : BarLineChartBase<*>> base(chart: T): T {
        val ctx = chart.context
        val face = face(ctx)
        chart.apply {
            setDrawGridBackground(false)
            description.isEnabled = false
            legend.isEnabled = false
            setScaleEnabled(false)
            setPinchZoom(false)
            isDoubleTapToZoomEnabled = false
            setBackgroundColor(0)
            setNoDataText("")
            setNoDataTextTypeface(face)
            setExtraOffsets(0f, 8f, 0f, 4f)
            xAxis.apply {
                position = XAxis.XAxisPosition.BOTTOM
                setDrawGridLines(false)
                setDrawAxisLine(false)
                textColor = ctx.color(R.color.text_secondary)
                textSize = 10f
                typeface = face
                granularity = 1f
                yOffset = 6f
            }
            axisLeft.apply {
                setDrawGridLines(true)
                gridColor = ctx.color(R.color.grid)
                gridLineWidth = 1f
                setDrawAxisLine(false)
                textColor = ctx.color(R.color.text_muted)
                textSize = 9f
                typeface = face
                axisMinimum = 0f
                setLabelCount(4, false)
                setDrawLimitLinesBehindData(true)
                valueFormatter = compactCurrency
                xOffset = 8f
            }
            axisRight.isEnabled = false
        }
        return chart
    }

    fun bar(chart: BarChart): BarChart = base(chart).apply {
        setDrawValueAboveBar(true)
        setFitBars(true)
        isHighlightFullBarEnabled = false
    }

    fun line(chart: LineChart): LineChart = base(chart).apply {
        isHighlightPerDragEnabled = true
        isHighlightPerTapEnabled = true
    }
}
