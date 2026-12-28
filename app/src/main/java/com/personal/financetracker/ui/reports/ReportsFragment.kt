package com.personal.financetracker.ui.reports

import android.content.res.ColorStateList
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.PopupMenu
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import com.google.android.material.transition.MaterialFadeThrough
import androidx.navigation.fragment.findNavController
import com.personal.financetracker.R
import com.personal.financetracker.data.Transaction
import com.personal.financetracker.databinding.FragmentReportsBinding
import com.personal.financetracker.databinding.ItemCategoryRowBinding
import com.personal.financetracker.databinding.ItemSimpleRowBinding
import com.personal.financetracker.databinding.ItemStatTileBinding
import com.personal.financetracker.databinding.ItemTransactionBinding
import com.personal.financetracker.databinding.SectionBreakdownBinding
import com.personal.financetracker.databinding.SectionCashflowBinding
import com.personal.financetracker.domain.*
import com.personal.financetracker.ui.common.*
import com.personal.financetracker.ui.transactions.TransactionRow
import com.personal.financetracker.util.Formatters
import kotlin.math.abs

/**
 * Reports. Spending and Income share one layout (a ring of the categories around the total, its change,
 * a trend, a comparison table and the detail behind it); Cash flow is an income statement with the
 * flow diagram, in-and-out bars and the balance underneath.
 */
class ReportsFragment : Fragment() {

    private var _binding: FragmentReportsBinding? = null
    private val binding get() = _binding!!
    private val viewModel: ReportsViewModel by viewModels()

    private val bd: SectionBreakdownBinding get() = binding.breakdown
    private val cf: SectionCashflowBinding get() = binding.cashflow

    private var data: ReportData? = null
    private var tabChanged = true

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enterTransition = MaterialFadeThrough()
        exitTransition = MaterialFadeThrough()
    }

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        _binding = FragmentReportsBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)

        binding.periodPicker.onPrevious = { viewModel.previous() }
        binding.periodPicker.onNext = { viewModel.next() }
        binding.periodPicker.onLabelClick = { showGranularityMenu() }
        binding.btnCompare.setOnClickListener { showCompareMenu() }

        binding.tabs.select(viewModel.tab)
        binding.tabs.onSelected = { i -> viewModel.tab = i; tabChanged = true; data?.let { render(it) } }

        val chartFigure: (Float) -> String = { Formatters.formatChart(it.toDouble()) }
        bd.chartTrend.valueFormatter = chartFigure
        bd.chartWeekday.valueFormatter = chartFigure
        bd.chartPace.scaleFormatter = ::scaleLabel
        bd.chartPace.warm = true
        bd.ring.onSegmentSelected = { showRingSelection(it) }
        bd.ringCenter.setOnClickListener { bd.ring.select(-1); showRingSelection(-1) }
        cf.chartCashflow.showValues = false
        cf.chartBalance.showScale = false

        viewModel.queryLive.observe(viewLifecycleOwner) { q ->
            binding.periodPicker.bind(q.period)
            binding.tvCompare.text = "vs ${q.period.compareTarget(q.compareMode).mediumLabel} ↕"
        }
        viewModel.report.observe(viewLifecycleOwner) { data = it; render(it) }
    }

    /** "0", "1k", "2,5k": the scale printed at the right edge of a line chart. */
    private fun scaleLabel(v: Float): String = when {
        v == 0f -> "0"
        abs(v) >= 1000f -> (if (v % 1000f == 0f) (v / 1000f).toInt().toString() else "%.1f".format(java.util.Locale.GERMANY, v / 1000f)) + "k"
        else -> v.toInt().toString()
    }

    // ---------- Menus ----------

    private fun showGranularityMenu() {
        val pm = PopupMenu(requireContext(), binding.periodPicker, android.view.Gravity.CENTER)
        pm.menu.add(0, 0, 0, getString(R.string.period_month))
        pm.menu.add(0, 1, 1, getString(R.string.period_quarter))
        pm.menu.add(0, 2, 2, getString(R.string.period_year))
        pm.setOnMenuItemClickListener {
            viewModel.setGranularity(Granularity.values()[it.itemId]); true
        }
        pm.show()
    }

    private fun showCompareMenu() {
        val q = viewModel.currentQuery()
        val pm = PopupMenu(requireContext(), binding.btnCompare)
        pm.menu.add(0, 0, 0, "Previous ${q.period.noun}")
        pm.menu.add(0, 1, 1, getString(R.string.compare_last_year))
        pm.setOnMenuItemClickListener {
            viewModel.setCompareMode(if (it.itemId == 0) CompareMode.PREVIOUS else CompareMode.LAST_YEAR); true
        }
        pm.show()
    }

    // ---------- Render ----------

    private fun render(d: ReportData) {
        if (_binding == null) return
        val tab = viewModel.tab
        val showEmpty = !d.hasData && tab != 2
        binding.emptyState.visible(showEmpty)
        binding.breakdown.root.visible(tab != 2 && !showEmpty)
        binding.cashflow.root.visible(tab == 2)
        when (tab) {
            0 -> if (!showEmpty) renderBreakdown(d, TYPE_EXPENSE)
            1 -> if (!showEmpty) renderBreakdown(d, TYPE_INCOME)
            else -> renderCashFlow(d)
        }
        if (tabChanged) {
            tabChanged = false
            (if (tab == 2) binding.cashflow.root else binding.breakdown.root).staggerChildren(step = 40, maxItems = 8)
        }
    }

    /** A pill that says something good (mint), bad (coral) or neither (plain glass). */
    private fun pill(tv: android.widget.TextView, text: CharSequence, good: Boolean?) {
        tv.text = text
        when (good) {
            true -> tv.tintPill(R.color.income)
            false -> tv.tintPill(R.color.expense, R.color.expense_ink)
            null -> { tv.backgroundTintList = ColorStateList.valueOf(requireContext().color(R.color.glass_strong)); tv.setTextColor(requireContext().color(R.color.text_primary)) }
        }
    }

    // The ring on Spending and Income: what its middle shows when nothing is selected
    private var ringCats: List<CategoryStat> = emptyList()
    private var ringTotal = 0.0
    private var ringLabel = ""
    private var ringCount = ""
    private var ringNoun = ""

    private fun showRingSelection(index: Int) {
        val c = ringCats.getOrNull(index)
        bd.tvRingEmoji.visible(c != null)
        if (c != null) {
            bd.tvRingEmoji.text = c.emoji
            bd.tvTotalLabel.text = c.name
            bd.tvTotal.text = heroAmount(Formatters.formatAmount(c.amount))
            bd.tvCount.text = "${Formatters.formatPctPlain(c.share)} of $ringNoun"
        } else {
            bd.tvTotalLabel.text = ringLabel
            bd.tvTotal.countTo(ringTotal) { heroAmount(Formatters.formatAmount(it)) }
            bd.tvCount.text = ringCount
        }
    }

    /** "↑ +151,56 (+11%)", coloured by whether the direction is good news. */
    private fun deltaText(diff: Double, pct: Double?): String =
        "${if (diff >= 0) "↑" else "↓"} ${Formatters.formatSignedPlain(diff)}" + (pct?.let { " (${Formatters.formatPct(it)})" } ?: "")

    private fun dayLine(p: Period) = if (p.isCurrent()) "Day ${p.daysElapsed()} of ${p.dayCount}" else "${p.dayCount} days"

    private fun renderBreakdown(d: ReportData, type: String) {
        val ctx = requireContext()
        val isExpense = type == TYPE_EXPENSE
        val s = d.summary; val c = d.compareSummary
        val total = if (isExpense) s.expense else s.income
        val cmpTotal = if (isExpense) c.expense else c.income
        val count = if (isExpense) s.expenseCount else s.incomeCount
        val cats = if (isExpense) d.spendingCats else d.incomeCats

        // The ring: every category as a share of the total
        ringCats = cats; ringTotal = total
        ringLabel = getString(if (isExpense) R.string.total_spent else R.string.total_income)
        ringCount = resources.getQuantityString(R.plurals.transaction_count, count, count)
        ringNoun = getString(if (isExpense) R.string.spending else R.string.income).lowercase()
        bd.ring.setData(cats.map { RingChartView.Segment(it.amount.toFloat(), parseColor(it.color)) }, cats.sumOf { it.amount }.toFloat())
        showRingSelection(-1)

        val diff = total - cmpTotal
        when {
            cmpTotal == 0.0 && total == 0.0 -> { pill(bd.tvDelta, "—", null); bd.tvDeltaSub.text = "nothing to compare" }
            diff == 0.0 -> { pill(bd.tvDelta, "No change", null); bd.tvDeltaSub.text = "vs ${d.comparePeriod.mediumLabel}" }
            else -> {
                pill(bd.tvDelta, deltaText(diff, Analytics.pctChange(total, cmpTotal)), good = (diff > 0) != isExpense)
                bd.tvDeltaSub.text = "vs ${d.comparePeriod.mediumLabel}"
            }
        }

        bd.statPerDay.set(getString(R.string.per_day).replaceFirstChar { it.uppercase() },
            Formatters.formatPlain(if (isExpense) s.avgExpensePerDay else s.income / s.period.daysElapsed().coerceAtLeast(1)))
        bd.statPerTx.set(getString(R.string.per_entry), Formatters.formatPlain(if (isExpense) s.avgExpensePerTx else s.avgIncomePerTx))
        if (isExpense && d.period.isCurrent()) bd.statCount.set(getString(R.string.on_pace), Formatters.formatPlain(s.projectedExpense))
        else bd.statCount.set(getString(R.string.entries), count.toString())

        bd.tvProse.text = finding(d, cats, total, cmpTotal, count, isExpense)
        bd.tvProse.visible(cats.isNotEmpty())

        renderTrend(d, type)
        renderCategories(d, cats, type, isExpense)

        bd.cardPace.visible(isExpense && d.paceCurrent.isNotEmpty())
        if (isExpense) renderPace(d)
        bd.cardWeekday.visible(isExpense && d.weekdays.any { it.total > 0 })
        if (isExpense) renderWeekday(d)

        val notes = if (isExpense) d.topExpenseNotes else d.topIncomeNotes
        bd.cardNotes.visible(notes.isNotEmpty())
        renderNotes(notes)

        val largest = if (isExpense) d.largestExpenses else d.largestIncome
        bd.cardLargest.visible(largest.isNotEmpty())
        renderLargest(largest)
    }

    /** The sentence under the figures: how much the biggest category accounts for, and what is left without it. */
    private fun finding(d: ReportData, cats: List<CategoryStat>, total: Double, cmpTotal: Double, count: Int, isExpense: Boolean): CharSequence {
        val top = cats.firstOrNull() ?: return ""
        val p = Prose(requireContext())
        p.text("${top.name} is ").figure(Formatters.formatPctPlain(top.share)).text(" of the ${d.period.noun}.")
        val restCount = count - top.count
        if (cats.size > 1 && restCount > 0) {
            p.text(if (isExpense) " Take it out and you spent " else " The rest brought in ")
            p.figure(Formatters.formatAmount(total - top.amount))
            p.text(" across ${resources.getQuantityString(R.plurals.transaction_count, restCount, restCount)}")
        }
        val diff = total - cmpTotal
        if (cmpTotal > 0 && diff != 0.0) {
            val more = diff > 0
            p.text(if (cats.size > 1 && restCount > 0) ", " else " Overall ")
            p.flag("${Formatters.formatAmount(abs(diff))} ${if (more) "more" else "less"}", good = more != isExpense)
            p.text(" than in ${d.comparePeriod.mediumLabel}")
        }
        p.text(".")
        return p.build()
    }

    // ---------- Trend ----------

    private var trendPick = -1

    private fun renderTrend(d: ReportData, type: String) {
        val isExpense = type == TYPE_EXPENSE
        val pts = d.trend
        val avg = if (isExpense) d.avgExpenseBefore else d.avgIncomeBefore
        bd.tvTrendSub.text = "last ${pts.size} ${d.period.noun}s"
        bd.tvTrendAvg.text = avg?.let { "· · ·  avg ${Formatters.formatChart(it)}" } ?: ""
        val value = { p: TrendPoint -> if (isExpense) p.expense else p.income }
        bd.chartTrend.average = avg?.toFloat()
        bd.chartTrend.bars = pts.mapIndexed { i, p -> BarChartView.Bar(p.period.shortLabel, value(p).toFloat(), solid = i == pts.lastIndex) }
        trendPick = -1
        bd.tvTrendCap.text = getString(R.string.trend_hint)
        // First tap prints the figure; tapping the caption opens that period.
        bd.chartTrend.onBarSelected = { i ->
            trendPick = i
            bd.tvTrendCap.text = pts.getOrNull(i)?.let { "${it.period.label} · ${Formatters.formatAmount(value(it))}" + if (i != pts.lastIndex) "  ·  open →" else "" }
                ?: getString(R.string.trend_hint)
        }
        bd.tvTrendCap.setOnClickListener { pts.getOrNull(trendPick)?.takeIf { trendPick != pts.lastIndex }?.let { viewModel.setPeriod(it.period) } }
    }

    // ---------- Categories ----------

    private fun renderCategories(d: ReportData, cats: List<CategoryStat>, type: String, isExpense: Boolean) {
        val ctx = requireContext()
        bd.tvCatTitle.text = getString(if (isExpense) R.string.by_category else R.string.by_source)
        bd.tvCatNote.text = "${cats.size} in use"
        val same = d.period.shortLabel == d.comparePeriod.shortLabel
        bd.tvColCur.text = if (same) d.period.mediumLabel else d.period.shortLabel
        bd.tvColPrev.text = if (same) d.comparePeriod.mediumLabel else d.comparePeriod.shortLabel

        fun change(tv: android.widget.TextView, cur: Double, prev: Double) {
            val diff = cur - prev
            when {
                prev == 0.0 && cur > 0 -> { tv.text = getString(R.string.category_new); tv.setTextColor(ctx.color(R.color.text_muted)) }
                diff == 0.0 -> { tv.text = "—"; tv.setTextColor(ctx.color(R.color.text_muted)) }
                else -> { tv.text = Formatters.formatSignedPlain(diff); tv.applyDeltaColor(diff, higherIsGood = !isExpense) }
            }
        }

        bd.llCategories.removeAllViews()
        val max = cats.maxOfOrNull { it.amount } ?: 0.0
        cats.forEach { c ->
            val row = ItemCategoryRowBinding.inflate(layoutInflater, bd.llCategories, false)
            val tint = parseColor(c.color)
            row.dot.backgroundTintList = ColorStateList.valueOf(tint)
            row.bar.barColor = tint
            row.tvName.text = c.name
            row.tvAmount.text = Formatters.formatPlain(c.amount)
            row.tvPrev.text = if (c.compareAmount > 0) Formatters.formatPlain(c.compareAmount) else "—"
            change(row.tvDelta, c.amount, c.compareAmount)
            row.bar.animateTo(if (max > 0) (c.amount / max).toFloat() else 0f, delay = 30L * bd.llCategories.childCount)
            row.root.setOnClickListener { CategoryDetailSheet.show(childFragmentManager, c.name, type) }
            bd.llCategories.addView(row.root)
        }
        val cur = cats.sumOf { it.amount }; val prev = cats.sumOf { it.compareAmount }
        bd.tvTotCur.text = Formatters.formatPlain(cur)
        bd.tvTotPrev.text = if (prev > 0) Formatters.formatPlain(prev) else "—"
        change(bd.tvTotDelta, cur, prev)
    }

    // ---------- Pace ----------

    private fun renderPace(d: ReportData) {
        val current = d.period.isCurrent()
        val slots = maxOf(d.period.dayCount, d.comparePeriod.dayCount)
        bd.chartPace.apply {
            stepped = true
            this.slots = slots
            compare = d.paceCompare.map { it.toFloat() }
            projection = if (current && d.paceCurrent.size < slots) d.summary.projectedExpense.toFloat() else null
            projectionLabel = Formatters.formatChart(d.summary.projectedExpense)
            xLabels = listOf(0, slots / 4, slots / 2, slots * 3 / 4, slots - 1).distinct().map { it to (it + 1).toString() }
            main = d.paceCurrent.map { it.toFloat() }
        }
        bd.tvPaceLegendA.text = d.period.mediumLabel
        bd.tvPaceLegendB.text = d.comparePeriod.mediumLabel
        bd.paceLegendCLine.visible(bd.chartPace.projection != null)
        bd.tvPaceLegendC.visible(bd.chartPace.projection != null)

        val idx = d.paceCurrent.size - 1
        val now = d.paceCurrent.lastOrNull() ?: 0.0
        val then = d.paceCompare.getOrNull(idx)
        bd.tvPaceSub.visible(then != null && then > 0)
        if (then != null && then > 0) {
            val diff = now - then
            bd.tvPaceSub.text = Prose(requireContext())
                .text(if (current) "Day ${idx + 1}: " else "By the end: ")
                .figure("${Formatters.formatAmount(abs(diff))} ${if (diff >= 0) "ahead" else "behind"}")
                .text(" of the same point in ${d.comparePeriod.mediumLabel}.").build()
        }
    }

    // ---------- Weekday ----------

    private fun renderWeekday(d: ReportData) {
        val maxI = d.weekdays.indices.maxByOrNull { d.weekdays[it].average } ?: -1
        bd.chartWeekday.bars = d.weekdays.mapIndexed { i, w -> BarChartView.Bar(w.label, w.average.toFloat(), solid = i == maxI) }
        val top = d.weekdays.getOrNull(maxI)
        bd.tvWeekdayNote.visible(top != null && top.average > 0)
        if (top != null) {
            bd.tvWeekdayNote.text = Prose(requireContext()).figure(top.label).text(" costs you the most: about ")
                .figure(Formatters.formatAmount(top.average)).text(" each.").build()
        }
    }

    // ---------- Notes / largest ----------

    private fun renderNotes(notes: List<NoteStat>) {
        bd.llNotes.removeAllViews()
        notes.forEachIndexed { i, n ->
            val row = ItemSimpleRowBinding.inflate(layoutInflater, bd.llNotes, false)
            row.tvEmoji.text = n.emoji
            row.tvTitle.text = n.label
            row.tvSub.text = resources.getQuantityString(R.plurals.transaction_count, n.count, n.count)
            row.tvAmount.text = Formatters.formatAmount(n.amount)
            row.divider.visible(i < notes.lastIndex)
            bd.llNotes.addView(row.root)
        }
    }

    private fun renderLargest(list: List<Transaction>) {
        bd.llLargest.removeAllViews()
        list.forEachIndexed { i, tx ->
            val row = ItemTransactionBinding.inflate(layoutInflater, bd.llLargest, false)
            TransactionRow.bind(row, tx, showDate = true, showDivider = i < list.lastIndex)
            row.root.setOnClickListener { openTransaction(tx) }
            bd.llLargest.addView(row.root)
        }
    }

    private fun openTransaction(tx: Transaction) {
        findNavController().navigate(R.id.action_global_add, Bundle().apply { putLong("transactionId", tx.id) })
    }

    // ---------- Cash flow ----------

    private fun ledgerLine(parent: LinearLayout, c: CategoryStat) {
        val row = ItemStatTileBinding.inflate(layoutInflater, parent, false)
        row.set(c.name, Formatters.formatPlain(c.amount), dotColor = parseColor(c.color))
        parent.addView(row.root)
    }

    private fun renderCashFlow(d: ReportData) {
        val s = d.summary; val c = d.compareSummary
        cf.tvDay.text = dayLine(d.period)
        cf.tvNet.countTo(s.net) { heroAmount(Formatters.formatSigned(it)) }

        val netDiff = s.net - c.net
        cf.tvNetDelta.visible(c.txCount > 0)
        cf.tvNetDelta.text = "${deltaText(netDiff, null)} vs ${d.comparePeriod.mediumLabel}"
        cf.tvNetDelta.applyDeltaColor(netDiff, higherIsGood = true)

        // The verdict: saved or overspent
        val rate = s.savingsRate
        pill(cf.tvSavings, when {
            rate == null -> "No income recorded"
            rate >= 0 -> "Saved ${Formatters.formatPctPlain(rate)} of income"
            else -> "Overspent by ${Formatters.formatPctPlain(-rate)}"
        }, good = rate?.let { it >= 0 })

        // Income statement
        cf.tvStatementPeriod.text = d.period.label
        cf.llIncomeLines.removeAllViews(); cf.llSpendingLines.removeAllViews()
        d.incomeCats.forEach { ledgerLine(cf.llIncomeLines, it) }
        d.spendingCats.forEach { ledgerLine(cf.llSpendingLines, it) }
        cf.rowTotalIncome.set(getString(R.string.total_income), Formatters.formatPlain(s.income), strong = true, colorRes = R.color.income)
        cf.rowTotalSpending.set(getString(R.string.total_spending), Formatters.formatPlain(s.expense), strong = true)
        cf.rowNetSaved.set(getString(if (s.net >= 0) R.string.net_saved else R.string.net_overspent), Formatters.formatSignedPlain(s.net),
            strong = true, colorRes = if (s.net >= 0) R.color.income else R.color.expense_ink, large = true)

        // Flow
        cf.sankey.data = d.sankey
        val sankeyEmpty = d.sankey.sources.isEmpty() && d.sankey.targets.isEmpty()
        cf.sankey.visible(!sankeyEmpty)
        cf.tvSankeySub.text = when {
            sankeyEmpty -> getString(R.string.no_data_period)
            d.sankey.deficit > 0 -> "Spending exceeded income by ${Formatters.formatAmount(d.sankey.deficit)}"
            else -> getString(R.string.where_money_went_sub)
        }

        renderCashChart(d)
        renderBalance(d)
    }

    private fun renderCashChart(d: ReportData) {
        val pts = d.cashFlow
        cf.tvCashSub.text = "last ${pts.size} ${d.period.noun}s"
        val hint = "Tap a pair to read that ${d.period.noun}"
        cf.chartCashflow.bars = pts.mapIndexed { i, p -> BarChartView.Bar(p.period.shortLabel, p.income.toFloat(), p.expense.toFloat(), solid = i == pts.lastIndex) }
        cf.tvCashDetail.text = hint
        cf.chartCashflow.onBarSelected = { i ->
            cf.tvCashDetail.text = pts.getOrNull(i)?.let {
                "${it.period.mediumLabel} · in ${Formatters.formatChart(it.income)} · out ${Formatters.formatChart(it.expense)} · net ${Formatters.formatSignedPlain(it.net)}"
            } ?: hint
        }
    }

    private fun renderBalance(d: ReportData) {
        val pts = d.balance
        cf.chartBalance.visible(pts.isNotEmpty())
        cf.tvBalanceDetail.visible(pts.isNotEmpty())
        if (pts.isEmpty()) return
        val now = pts.last()
        fun note(p: Pair<Period, Double>, lead: String) =
            Prose(requireContext()).text(lead).figure(Formatters.formatAmount(p.second)).text(".").build()
        cf.chartBalance.apply {
            showDots = pts.size <= 14
            endLabel = Formatters.formatPlain(now.second)
            val n = pts.size
            val picks = if (n <= 7) (0 until n).toList() else listOf(0, n / 4, n / 2, n * 3 / 4, n - 1).distinct()
            xLabels = picks.map { it to pts[it].first.shortLabel }
            slots = n
            main = pts.map { it.second.toFloat() }
            onPointSelected = { i -> pts.getOrNull(i)?.let { cf.tvBalanceDetail.text = note(it, "${it.first.label}: ") } }
        }
        cf.tvBalanceDetail.text = note(now, "Now: ")
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }
}
