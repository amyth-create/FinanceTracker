package com.personal.financetracker.ui.dashboard

import android.content.res.ColorStateList
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import com.google.android.material.transition.MaterialFadeThrough
import androidx.navigation.fragment.findNavController
import androidx.recyclerview.widget.LinearLayoutManager
import com.personal.financetracker.R
import com.personal.financetracker.databinding.FragmentDashboardBinding
import com.personal.financetracker.databinding.ItemRingChipBinding
import com.personal.financetracker.databinding.ItemSimpleRowBinding
import com.personal.financetracker.domain.Analytics
import com.personal.financetracker.domain.CategoryStat
import com.personal.financetracker.domain.Period
import com.personal.financetracker.ui.MainActivity
import com.personal.financetracker.ui.common.*
import com.personal.financetracker.ui.transactions.TransactionAdapter
import com.personal.financetracker.util.Formatters
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.concurrent.TimeUnit

/**
 * Home: the month as a ring. The middle says what is left; each segment is a category's share of
 * income, so the empty part of the ring is the money not spent. Under it: money in and out, where the
 * month is heading, and what is coming up.
 */
class DashboardFragment : Fragment() {

    private var _binding: FragmentDashboardBinding? = null
    private val binding get() = _binding!!
    private val viewModel: DashboardViewModel by viewModels()
    private lateinit var adapter: TransactionAdapter

    private var data: DashboardData? = null
    private var chips: List<ItemRingChipBinding> = emptyList()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enterTransition = MaterialFadeThrough()
        exitTransition = MaterialFadeThrough()
    }

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        _binding = FragmentDashboardBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)

        adapter = TransactionAdapter(showDate = true) { tx ->
            findNavController().navigate(R.id.action_global_add, Bundle().apply { putLong("transactionId", tx.id) })
        }
        binding.rvRecent.layoutManager = LinearLayoutManager(requireContext())
        binding.rvRecent.adapter = adapter

        binding.btnSettings.setOnClickListener { findNavController().navigate(R.id.action_dashboard_to_settings) }
        binding.tvSeeAll.setOnClickListener { (activity as? MainActivity)?.selectTab(R.id.transactions) }
        binding.tvSeePlanned.setOnClickListener { (activity as? MainActivity)?.selectTab(R.id.planned) }
        binding.btnPrev.setOnClickListener { viewModel.previous() }
        binding.btnNext.setOnClickListener { viewModel.next() }

        binding.ring.onSegmentSelected = { showSelection(it) }
        binding.ringCenter.setOnClickListener { binding.ring.select(-1); showSelection(-1) }
        binding.spark.bare = true
        binding.spark.warm = true
        binding.spark.stepped = true

        viewModel.data.observe(viewLifecycleOwner) { data = it; render(it) }
    }

    private fun month(p: Period) = p.startDate.format(DateTimeFormatter.ofPattern("MMMM", Locale.getDefault()))

    private fun small(formatted: String) = heroAmount(formatted, 0.62f, requireContext().color(R.color.text_secondary))

    private fun render(d: DashboardData) {
        val ctx = requireContext()
        val s = d.summary
        val p = d.period

        binding.tvGreeting.text = Formatters.greeting()
        binding.tvMonth.text = p.label
        // The future is reachable but dimmed
        binding.btnNext.alpha = if (p.next().start > System.currentTimeMillis()) 0.3f else 1f

        // The ring: every category as a share of income. Without income it is a share of spending.
        val cats = d.categories
        val whole = maxOf(s.income, s.expense).toFloat()
        binding.ring.setData(cats.map { RingChartView.Segment(it.amount.toFloat(), parseColor(it.color)) }, whole)
        binding.llChips.removeAllViews()
        chips = cats.mapIndexed { i, c ->
            ItemRingChipBinding.inflate(layoutInflater, binding.llChips, false).also { chip ->
                chip.dot.backgroundTintList = ColorStateList.valueOf(parseColor(c.color))
                chip.tvName.text = c.name.substringBefore(" &")
                chip.tvPct.text = Formatters.formatPctPlain(c.share)
                chip.root.setOnClickListener {
                    val pick = if (binding.ring.selected == i) -1 else i
                    binding.ring.select(pick); showSelection(pick)
                }
                binding.llChips.addView(chip.root)
            }
        }
        showSelection(-1)

        // Money in, money out, and everything there is
        binding.tvIncome.text = small(Formatters.formatAmount(s.income))
        binding.tvSpent.text = small(Formatters.formatAmount(s.expense))
        binding.tvBalance.text = small(Formatters.formatAmount(d.balance))

        renderForecast(d)

        // Upcoming
        binding.llUpcoming.removeAllViews()
        binding.llUpcoming.visible(d.upcoming.isNotEmpty())
        binding.tvUpcomingEmpty.visible(d.upcoming.isEmpty())
        val today = Formatters.startOfDay(System.currentTimeMillis())
        d.upcoming.forEachIndexed { i, pay ->
            val row = ItemSimpleRowBinding.inflate(layoutInflater, binding.llUpcoming, false)
            row.tvEmoji.text = pay.categoryEmoji
            row.tvTitle.text = pay.note.ifBlank { pay.categoryName }
            val days = TimeUnit.MILLISECONDS.toDays(Formatters.startOfDay(pay.plannedDate) - today).toInt()
            val rel = when {
                days < 0 -> getString(R.string.overdue)
                days == 0 -> getString(R.string.due_today)
                days == 1 -> getString(R.string.tomorrow)
                else -> getString(R.string.in_days, days)
            }
            row.tvSub.text = "${Formatters.formatDateShort(pay.plannedDate)} · ${rel.replaceFirstChar { it.lowercase() }}"
            if (days < 0) row.tvSub.setTextColor(ctx.color(R.color.expense_ink))
            val income = pay.type == "income"
            row.tvAmount.text = (if (income) "+" else "−") + Formatters.formatAmount(pay.amount)
            if (income) row.tvAmount.setTextColor(ctx.color(R.color.income))
            row.divider.visible(i < d.upcoming.lastIndex)
            binding.llUpcoming.addView(row.root)
        }

        // Recurring
        binding.llRecurring.removeAllViews()
        binding.cardRecurring.visible(d.recurring.isNotEmpty())
        d.recurring.forEachIndexed { i, r ->
            val row = ItemSimpleRowBinding.inflate(layoutInflater, binding.llRecurring, false)
            row.tvEmoji.text = r.emoji
            row.tvEmoji.tintTile(r.color)
            row.tvTitle.text = r.name
            row.tvSub.text = "next ${Formatters.formatDateShort(r.nextDue)}"
            row.tvAmount.text = "≈ ${Formatters.formatAmount(r.amount)}"
            row.divider.visible(i < d.recurring.lastIndex)
            binding.llRecurring.addView(row.root)
        }

        // Recent
        adapter.submitList(d.recent)
        binding.emptyState.visible(d.totalCount == 0)
        binding.cardRecent.visible(d.totalCount > 0)
    }

    /** The middle of the ring: what is left, or the category whose segment is selected. */
    private fun showSelection(index: Int) {
        val d = data ?: return
        val s = d.summary
        val c: CategoryStat? = d.categories.getOrNull(index)
        chips.forEachIndexed { i, chip -> chip.root.isSelected = i == index }
        binding.tvRingEmoji.visible(c != null)
        if (c != null) {
            binding.tvRingEmoji.text = c.emoji
            binding.tvRingLabel.text = c.name
            binding.tvNet.text = heroAmount(Formatters.formatAmount(c.amount))
            binding.tvRingPill.text = getString(R.string.pct_of_spending, Formatters.formatPctPlain(c.share))
            binding.tvRingPill.visible(true)
            return
        }
        val p = d.period
        binding.tvRingLabel.text = when {
            !p.isCurrent() -> getString(R.string.net_in, month(p))
            s.net >= 0 -> getString(R.string.left_this_month)
            else -> getString(R.string.over_this_month)
        }
        binding.tvNet.countTo(s.net) { heroAmount(Formatters.formatSigned(it)) }
        binding.tvRingPill.visible(s.txCount > 0)
        binding.tvRingPill.text = when {
            s.income > 0 -> getString(R.string.pct_of_income_spent, Formatters.formatPctPlain(s.expense / s.income))
            else -> getString(R.string.no_income_yet)
        }
    }

    /** Where the month is heading: the running total so far, and a dotted line to where it ends at this pace. */
    private fun renderForecast(d: DashboardData) {
        val s = d.summary
        val p = d.period
        binding.cardForecast.visible(s.expense > 0)
        if (s.expense <= 0) return
        val current = p.isCurrent()
        val elapsed = p.daysElapsed().coerceIn(1, p.dayCount)

        binding.tvForecastLabel.text = getString(if (current) R.string.forecast else R.string.spending)
        binding.tvForecast.text =
            if (current) getString(R.string.on_pace_for_amount, Formatters.formatAmount(s.projectedExpense))
            else getString(R.string.amount_a_day, Formatters.formatAmount(s.avgExpensePerDay))

        val pct = Analytics.pctChange(s.expense, d.previous.expense)
        binding.tvForecastTag.visible(pct != null && pct != 0.0)
        if (pct != null && pct != 0.0) {
            binding.tvForecastTag.text = "${Formatters.formatPct(pct)} vs ${p.previous().shortLabel}"
            if (pct > 0) binding.tvForecastTag.tintPill(R.color.expense, R.color.expense_ink) else binding.tvForecastTag.tintPill(R.color.income)
        }

        var sum = 0f
        val running = d.daily.take(elapsed).map { sum += it.toFloat(); sum }
        binding.spark.apply {
            slots = p.dayCount
            projection = if (current && elapsed < p.dayCount) s.projectedExpense.toFloat() else null
            main = running
        }
        val short = p.shortLabel
        binding.tvAxisStart.text = "1 $short"
        binding.tvAxisMid.text = if (current) getString(R.string.today).lowercase() else ""
        binding.tvAxisEnd.text = "${p.dayCount} $short"
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
        chips = emptyList()
    }
}
