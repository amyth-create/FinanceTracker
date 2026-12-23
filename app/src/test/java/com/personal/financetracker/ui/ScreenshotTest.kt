package com.personal.financetracker.ui

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import androidx.core.widget.NestedScrollView
import androidx.test.core.app.ActivityScenario
import androidx.test.core.app.ApplicationProvider
import com.google.android.material.bottomnavigation.BottomNavigationView
import com.personal.financetracker.R
import com.personal.financetracker.data.AppDatabase
import com.personal.financetracker.ui.common.SegmentedControl
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.concurrent.TimeUnit

/**
 * Renders the real screens on the JVM (no emulator) and writes PNGs to app/build/screenshots.
 * Run: ./gradlew testDebugUnitTest --tests '*ScreenshotTest*'
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34])
class ScreenshotTest {

    private val outDir = File("build/screenshots").apply { mkdirs() }

    private fun sampleCsv(): File {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        fun day(monthsAgo: Int, d: Int): String = fmt.format(Calendar.getInstance().apply {
            add(Calendar.MONTH, -monthsAgo); set(Calendar.DAY_OF_MONTH, d.coerceAtMost(getActualMaximum(Calendar.DAY_OF_MONTH)))
        }.time)
        val today = Calendar.getInstance().get(Calendar.DAY_OF_MONTH)
        val rows = StringBuilder("Date,Type,Amount,Category,Note\n")
        for (m in 5 downTo 0) {
            val k = 1.0 + (5 - m) * 0.07
            rows.append("${day(m, 1)},income,2840.00,Salary,Monthly salary\n")
            rows.append("${day(m, 2)},expense,${"%.2f".format(Locale.US, 940.0)},Housing & Rent,Rent\n")
            rows.append("${day(m, 3)},expense,${"%.2f".format(Locale.US, 61.37 * k)},Groceries,Weekly shop\n")
            rows.append("${day(m, 5)},expense,${"%.2f".format(Locale.US, 23.9 * k)},Food & Drink,Lunch\n")
            rows.append("${day(m, 6)},expense,12.99,Subscriptions,Music\n")
            rows.append("${day(m, 8)},expense,${"%.2f".format(Locale.US, 48.2 * k)},Transport,Monthly pass\n")
            rows.append("${day(m, 10)},expense,${"%.2f".format(Locale.US, 74.15 * k)},Groceries,Weekly shop\n")
            rows.append("${day(m, 12)},expense,${"%.2f".format(Locale.US, 36.4 * k)},Food & Drink,Dinner out\n")
            if (m % 2 == 0) rows.append("${day(m, 14)},expense,129.00,Shopping,Shoes\n")
            if (m == 0 || m == 3) rows.append("${day(m, 15)},income,310.50,Freelance,Logo work\n")
            rows.append("${day(m, 17)},expense,${"%.2f".format(Locale.US, 58.6 * k)},Utilities,Electricity\n")
            rows.append("${day(m, minOf(20, if (m == 0) today else 20))},expense,${"%.2f".format(Locale.US, 19.5 * k)},Entertainment,Cinema\n")
        }
        return File.createTempFile("seed", ".csv").apply { writeText(rows.toString()) }
    }

    private fun settle(ms: Long = 2500) {
        val end = System.currentTimeMillis() + ms
        while (System.currentTimeMillis() < end) {
            shadowOf(Looper.getMainLooper()).idleFor(120, TimeUnit.MILLISECONDS)
            Thread.sleep(40)
        }
        shadowOf(Looper.getMainLooper()).idleFor(3, TimeUnit.SECONDS)
    }

    private fun shoot(scenario: ActivityScenario<MainActivity>, name: String) {
        scenario.onActivity { a ->
            val root = a.window.decorView
            val bmp = Bitmap.createBitmap(root.width, root.height, Bitmap.Config.ARGB_8888)
            root.draw(Canvas(bmp))
            FileOutputStream(File(outDir, "$name.png")).use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }

    private fun scrollOf(a: MainActivity, anchor: Int): NestedScrollView? {
        var v: android.view.View? = a.findViewById(anchor)
        while (v != null && v !is NestedScrollView) v = v.parent as? android.view.View
        return v as? NestedScrollView
    }
    private fun scrollReports(a: MainActivity, y: Int) { scrollOf(a, R.id.tabs)?.scrollTo(0, y) }

    private fun run(prefix: String) {
        val ctx = ApplicationProvider.getApplicationContext<android.content.Context>()
        // The database singleton outlives a test, so start each run from the same rows.
        val db = AppDatabase.getDatabase(ctx).openHelper.writableDatabase
        db.execSQL("DELETE FROM transactions")
        db.execSQL("DELETE FROM planned_payments")
        val day = 86_400_000L
        listOf(Triple("Car insurance", 48.20, 3), Triple("Gym membership", 24.90, 7)).forEach { (note, amount, inDays) ->
            db.execSQL(
                "INSERT INTO planned_payments (type, amount, categoryId, categoryName, categoryEmoji, categoryColor, note, plannedDate, isDone) VALUES ('expense', ?, 1, 'Other', '📦', '#94A3B8', ?, ?, 0)",
                arrayOf<Any>(amount, note, System.currentTimeMillis() + inDays * day)
            )
        }
        val intent = Intent(ctx, MainActivity::class.java).putExtra("import_csv", sampleCsv().absolutePath)
        ActivityScenario.launch<MainActivity>(intent).use { sc ->
            fun tab(id: Int) { sc.onActivity { it.findViewById<BottomNavigationView>(R.id.bottom_nav).selectedItemId = id }; settle() }
            settle(4000)
            shoot(sc, "${prefix}_home")
            for ((i, y) in listOf(1150, 2300).withIndex()) {
                sc.onActivity { scrollOf(it, R.id.day_strip)?.scrollTo(0, y) }; settle(500); shoot(sc, "${prefix}_home_${i + 2}")
            }
            tab(R.id.transactions); shoot(sc, "${prefix}_activity")
            tab(R.id.reports); shoot(sc, "${prefix}_reports")
            for ((i, y) in listOf(1250, 2500, 3750).withIndex()) {
                sc.onActivity { scrollReports(it, y) }; settle(600); shoot(sc, "${prefix}_reports_${i + 2}")
            }
            sc.onActivity { scrollReports(it, 0); it.findViewById<SegmentedControl>(R.id.tabs).select(2, notify = true) }
            settle(); shoot(sc, "${prefix}_cashflow")
            sc.onActivity { scrollReports(it, 1250) }; settle(600); shoot(sc, "${prefix}_cashflow_2")
            tab(R.id.planned); shoot(sc, "${prefix}_planned")
            tab(R.id.dashboard)
            sc.onActivity { it.findViewById<android.view.View>(R.id.btn_settings).performClick() }
            settle(); shoot(sc, "${prefix}_settings")
            sc.onActivity { it.onBackPressedDispatcher.onBackPressed() }; settle(800)
            sc.onActivity { it.findViewById<android.view.View>(R.id.fab_add).performClick() }
            settle(); shoot(sc, "${prefix}_add")
        }
    }

    @Test @Config(qualifiers = "w360dp-h780dp-xhdpi")
    fun light() = run("light")

    @Test @Config(qualifiers = "w360dp-h780dp-night-xhdpi")
    fun dark() = run("dark")
}
