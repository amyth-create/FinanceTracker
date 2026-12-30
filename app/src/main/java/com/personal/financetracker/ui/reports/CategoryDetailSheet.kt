package com.personal.financetracker.ui.reports

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.fragment.app.FragmentManager
import androidx.fragment.app.viewModels
import androidx.navigation.fragment.findNavController
import androidx.recyclerview.widget.LinearLayoutManager
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.bottomsheet.BottomSheetDialogFragment
import com.personal.financetracker.R
import com.personal.financetracker.databinding.SheetCategoryDetailBinding
import com.personal.financetracker.domain.TYPE_EXPENSE
import com.personal.financetracker.ui.common.*
import com.personal.financetracker.ui.transactions.TransactionAdapter
import com.personal.financetracker.util.Formatters

/** Drill-down for one category within the currently selected report period. */
class CategoryDetailSheet : BottomSheetDialogFragment() {

    private var _b: SheetCategoryDetailBinding? = null
    private val b get() = _b!!
    private val viewModel: ReportsViewModel by viewModels(ownerProducer = { requireParentFragment() })

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        _b = SheetCategoryDetailBinding.inflate(inflater, container, false)
        return b.root
    }

    override fun onStart() {
        super.onStart()
        (dialog as? BottomSheetDialog)?.behavior?.apply {
            state = BottomSheetBehavior.STATE_EXPANDED
            skipCollapsed = true
        }
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        val name = requireArguments().getString(ARG_NAME) ?: return
        val type = requireArguments().getString(ARG_TYPE) ?: TYPE_EXPENSE
        val d = viewModel.categoryDetail(name, type)
        val ctx = requireContext()
        val isExpense = type == TYPE_EXPENSE

        b.tvEmoji.text = d.emoji
        b.tvEmoji.tintTile(d.color)
        b.tvName.text = d.name
        b.tvPeriod.text = d.period.label
        b.tvTotal.text = Formatters.formatAmount(d.total)

        b.statShare.set("Share of ${if (isExpense) "spending" else "income"}", Formatters.formatPctPlain(d.share))
        b.statCount.set(getString(R.string.entries), d.count.toString())
        b.statAvg.set("Average each", Formatters.formatPlain(if (d.count > 0) d.total / d.count else 0.0))
        val diff = d.total - d.compareTotal
        val good = (diff > 0) != isExpense
        b.statDelta.set("vs ${d.comparePeriod.mediumLabel}", when {
            d.compareTotal > 0 && diff != 0.0 -> Formatters.formatPct(diff / d.compareTotal)
            d.compareTotal > 0 -> "—"
            d.total > 0 -> getString(R.string.category_new)
            else -> "—"
        }, colorRes = if (d.compareTotal > 0 && diff != 0.0) (if (good) R.color.income else R.color.expense_ink) else null)

        b.chartHistory.valueFormatter = { Formatters.formatChart(it.toDouble()) }
        b.chartHistory.bars = d.history.mapIndexed { i, (period, v) -> BarChartView.Bar(period.shortLabel, v.toFloat(), solid = i == d.history.lastIndex) }

        b.tvTxTitle.text = resources.getQuantityString(R.plurals.transaction_count, d.count, d.count)
        val adapter = TransactionAdapter(showDate = true) { tx ->
            dismiss()
            requireParentFragment().findNavController()
                .navigate(R.id.action_global_add, Bundle().apply { putLong("transactionId", tx.id) })
        }
        b.rvTransactions.layoutManager = LinearLayoutManager(ctx)
        b.rvTransactions.adapter = adapter
        adapter.submitList(d.transactions)
    }

    override fun onDestroyView() { super.onDestroyView(); _b = null }

    companion object {
        private const val ARG_NAME = "name"
        private const val ARG_TYPE = "type"
        fun show(fm: FragmentManager, name: String, type: String) {
            CategoryDetailSheet().apply {
                arguments = Bundle().apply { putString(ARG_NAME, name); putString(ARG_TYPE, type) }
            }.show(fm, "category_detail")
        }
    }
}
