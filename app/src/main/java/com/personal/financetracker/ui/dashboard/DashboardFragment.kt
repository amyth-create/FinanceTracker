package com.personal.financetracker.ui.dashboard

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
import com.personal.financetracker.databinding.ItemCategoryMiniBinding
import com.personal.financetracker.databinding.ItemDueBinding
import com.personal.financetracker.databinding.ItemSimpleRowBinding
import com.personal.financetracker.domain.Analytics
import com.personal.financetracker.domain.Period
import com.personal.financetracker.ui.MainActivity
import com.personal.financetracker.ui.common.*
import com.personal.financetracker.ui.transactions.TransactionAdapter
import com.personal.financetracker.util.Formatters
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.concurrent.TimeUnit

/** Home: the month as a statement. One figure, the ledger behind it, a bar per day, and what the app noticed. */
class DashboardFragment : Fragment() {

    private var _binding: FragmentDashboardBinding? = null
    private val binding get() = _binding!!
    private val viewModel: DashboardViewModel by viewModels()
    private lateinit var adapter: TransactionAdapter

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

        binding.fabAdd.setOnClickListener { findNavController().navigate(R.id.action_global_add) }
        binding.btnSettings.setOnClickListener { findNavController().navigate(R.id.action_dashboard_to_settings) }
        binding.tvSeeAll.setOnClickListener { (activity as? MainActivity)?.selectTab(R.id.transactions) }
        binding.tvSeeReports.setOnClickListener { (activity as? MainActivity)?.selectTab(R.id.reports) }
        binding.tvSeePlanned.setOnClickListener { (activity as? MainActivity)?.selectTab(R.id.planned) }
        binding.periodPicker.onPrevious = { viewModel.previous() }
        binding.periodPicker.onNext = { viewModel.next() }

        viewModel.data.observe(viewLifecycleOwner) { render(it) }
    }

    private fun month(p: Period) = p.startDate.format(DateTimeFormatter.ofPattern("MMMM", Locale.getDefault()))

    private fun render(d: DashboardData) {
        val ctx = requireContext()
        val s = d.summary
        val p = d.period
        binding.periodPicker.bind(p)

        // The figure and its ledger
        binding.tvDay.text = if (p.isCurrent()) "Day ${p.daysElapsed()} of ${p.dayCount}" else "${p.dayCount} days"
        binding.tvNet.countTo(s.net) { heroAmount(Formatters.formatSigned(it)) }
        binding.rowIncome.set(getString(R.string.income), Formatters.formatPlain(s.income), colorRes = R.color.income)
        binding.rowSpent.set(getString(R.string.spent), Formatters.formatPlain(s.expense))
        binding.rowNet.set(getString(R.string.net), Formatters.formatSignedPlain(s.net), strong = true)
        binding.rowBalance.set(getString(R.string.total_balance), Formatters.formatPlain(d.balance))

        // One bar per day
        val short = p.shortLabel
        binding.tvStripRange.text = "1 – ${p.dayCount} $short"
        binding.dayStrip.setData(d.daily, p.daysElapsed(), if (p.isCurrent()) p.daysElapsed() - 1 else -1)
        fun caption(i: Int) {
            if (i < 0) {
                binding.tvStripCap.text = getString(R.string.tap_a_day)
                binding.tvStripAmount.text = if (p.isCurrent()) getString(R.string.today_marker) else ""
                return
            }
            val a = d.daily.getOrElse(i) { 0.0 }
            binding.tvStripCap.text = "${i + 1} $short · " + when {
                i >= p.daysElapsed() -> "not yet"
                a > 0 -> "spent"
                else -> "nothing spent"
            }
            binding.tvStripAmount.text = if (a > 0) Formatters.formatAmount(a) else "—"
        }
        binding.dayStrip.onDaySelected = ::caption
        caption(-1)

        // What the app noticed, as a sentence
        val pct = Analytics.pctChange(s.expense, d.previous.expense)
        binding.tvProse.text = when {
            s.txCount == 0 -> "Nothing recorded in ${month(p)} yet."
            s.expense <= 0 -> Prose(ctx).text("Nothing spent in ${month(p)} so far, and ").figure(Formatters.formatAmount(s.income)).text(" in.").build()
            else -> Prose(ctx).apply {
                if (p.isCurrent()) {
                    text("You are spending about ").figure(Formatters.formatAmount(s.avgExpensePerDay)).text(" a day. At this pace ${month(p)} closes at ")
                    figure(Formatters.formatAmount(s.projectedExpense))
                } else {
                    text("You spent about ").figure(Formatters.formatAmount(s.avgExpensePerDay)).text(" a day in ${month(p)}, ")
                    figure(Formatters.formatAmount(s.expense)).text(" in all")
                }
                if (pct != null && pct != 0.0) {
                    text(", ").flag("${Formatters.formatPctPlain(kotlin.math.abs(pct))} ${if (pct > 0) "above" else "below"}", good = pct < 0).text(" ${month(p.previous())}")
                }
                text(".")
            }.build()
        }

        // Where it went
        val shown = d.categories.take(5)
        val rest = d.categories.drop(5)
        binding.llCategories.removeAllViews()
        binding.cardCategories.visible(shown.isNotEmpty())
        val max = shown.maxOfOrNull { it.amount } ?: 0.0
        shown.forEach { c ->
            val row = ItemCategoryMiniBinding.inflate(layoutInflater, binding.llCategories, false)
            row.tvName.text = c.name
            row.tvAmount.text = Formatters.formatPlain(c.amount)
            row.tvPct.text = Formatters.formatPctPlain(c.share)
            row.root.setOnClickListener { (activity as? MainActivity)?.selectTab(R.id.reports) }
            binding.llCategories.addView(row.root)
            row.bar.animateTo(if (max > 0) (c.amount / max).toFloat() else 0f, delay = 40L * binding.llCategories.childCount)
        }
        binding.tvMore.visible(rest.isNotEmpty())
        binding.tvMore.text = "+ ${rest.size} more · ${Formatters.formatPlain(rest.sumOf { it.amount })}"
        binding.llCategories.staggerChildren()

        // Coming up
        binding.llUpcoming.removeAllViews()
        binding.tvUpcomingEmpty.visible(d.upcoming.isEmpty())
        val today = Formatters.startOfDay(System.currentTimeMillis())
        val dayFmt = java.text.SimpleDateFormat("d", Locale.getDefault())
        val monFmt = java.text.SimpleDateFormat("MMM", Locale.getDefault())
        d.upcoming.forEach { pay ->
            val row = ItemDueBinding.inflate(layoutInflater, binding.llUpcoming, false)
            row.tvDay.text = dayFmt.format(java.util.Date(pay.plannedDate))
            row.tvMonth.text = monFmt.format(java.util.Date(pay.plannedDate))
            row.tvTitle.text = pay.note.ifBlank { pay.categoryName }
            val days = TimeUnit.MILLISECONDS.toDays(Formatters.startOfDay(pay.plannedDate) - today).toInt()
            row.tvSub.text = when {
                days < 0 -> getString(R.string.overdue)
                days == 0 -> getString(R.string.due_today)
                days == 1 -> getString(R.string.tomorrow)
                else -> getString(R.string.in_days, days)
            }
            row.tvSub.setTextColor(ctx.color(if (days < 0) R.color.expense else R.color.text_muted))
            row.tvAmount.text = (if (pay.type == "income") "+" else "−") + Formatters.formatPlain(pay.amount)
            if (pay.type == "income") row.tvAmount.setTextColor(ctx.color(R.color.income))
            binding.llUpcoming.addView(row.root)
        }

        // Recurring
        binding.llRecurring.removeAllViews()
        binding.cardRecurring.visible(d.recurring.isNotEmpty())
        d.recurring.forEach { r ->
            val row = ItemSimpleRowBinding.inflate(layoutInflater, binding.llRecurring, false)
            row.tvTitle.text = r.name
            row.tvSub.text = "next ${Formatters.formatDateShort(r.nextDue)}"
            row.tvAmount.text = "≈ ${Formatters.formatPlain(r.amount)}"
            binding.llRecurring.addView(row.root)
        }

        // Latest entries
        adapter.submitList(d.recent)
        binding.emptyState.visible(d.totalCount == 0)
        binding.cardRecent.visible(d.totalCount > 0)
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }
}
