package com.hafizlik.app.hafizlik_app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.util.Calendar
import java.util.TimeZone

/** Widget'ları gerçek Android düzeniyle çizer, içeriğini denetler ve resmini kaydeder. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "tr-w360dp-h780dp-xhdpi", application = android.app.Application::class)
class WidgetGorunumTest {
    private val c: Context get() = RuntimeEnvironment.getApplication()

    private fun an(gun: Int, saat: Int, dk: Int) = Calendar.getInstance().apply {
        clear(); set(2026, Calendar.DECEMBER, gun, saat, dk)
    }.timeInMillis

    private fun kaydet() {
        TimeZone.setDefault(TimeZone.getTimeZone("Europe/Istanbul"))
        val v = listOf("İmsak" to (6 to 45), "Güneş" to (8 to 17), "Öğle" to (13 to 8),
            "İkindi" to (15 to 27), "Akşam" to (17 to 49), "Yatsı" to (19 to 16))
        val satir = (25..27).flatMap { g -> v.map { (ad, s) -> "${an(g, s.first, s.second)},$ad,x" } }
        c.getSharedPreferences("FlutterSharedPreferences", 0).edit()
            .putString("flutter.widget_zaman_cizelgesi", satir.joinToString("|"))
            .putString("flutter.widget_dersler", "2026-12-25,361,18,Furkan|2026-12-26,381,19,Neml")
            .putString("flutter.tamamlanan_gunler", "[\"2026-12-22\",\"2026-12-23\",\"2026-12-24\"]")
            .putString("flutter.widget_kuran", "562,Mülk").commit()
    }

    private fun ciz(w: HafizlikWidget, ad: String, g: Int, y: Int, simdi: Long): View {
        val veri = WidgetVerisi(c, simdi)
        val kap = FrameLayout(c)
        val ic = w.gorunum(c, veri, g, y).apply(c, kap)
        kap.addView(ic, ViewGroup.LayoutParams(-1, -1))
        val d = c.resources.displayMetrics.density
        val (gp, yp) = (g * d).toInt() to (y * d).toInt()
        kap.measure(View.MeasureSpec.makeMeasureSpec(gp, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(yp, View.MeasureSpec.EXACTLY))
        kap.layout(0, 0, gp, yp)
        val b = Bitmap.createBitmap(gp, yp, Bitmap.Config.ARGB_8888)
        kap.draw(Canvas(b))
        val f = File(System.getProperty("user.dir"), "build/widget/$ad.png")
        f.parentFile!!.mkdirs()
        f.outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
        tasmaYok(kap, ad)
        return kap
    }

    /** Hiçbir yazı kesilmez veya kutusundan taşmaz. */
    private fun tasmaYok(v: View, ad: String) {
        if (v is TextView && v.visibility == View.VISIBLE && v.text.isNotEmpty()) {
            val l = v.layout ?: return
            assertEquals("$ad: '${v.text}' kesildi", 0, l.getEllipsisCount(l.lineCount - 1))
        }
        if (v is ViewGroup) for (i in 0 until v.childCount) {
            val x = v.getChildAt(i)
            if (x.visibility != View.VISIBLE) continue
            assertTrue("$ad: ${x.javaClass.simpleName} taşıyor", x.right <= v.width && x.bottom <= v.height)
            tasmaYok(x, ad)
        }
    }

    private fun yazilar(v: View): String = when (v) {
        is TextView -> v.text.toString()
        is ViewGroup -> (0 until v.childCount).joinToString(" ") { yazilar(v.getChildAt(it)) }
        else -> ""
    }

    private fun hepsi(ek: String) {
        kaydet()
        val ogleSonrasi = an(25, 13, 50)
        val k = yazilar(ciz(VakitWidgetKompaktProvider(), "kompakt$ek", 156, 84, ogleSonrasi))
        assertTrue(k, k.contains("İkindi") && k.contains("15:27") && k.contains("kaldı"))
        val o = yazilar(ciz(VakitWidgetProvider(), "vakit$ek", 328, 160, ogleSonrasi))
        for (s in listOf("06:45", "08:17", "13:08", "17:49", "19:16")) assertTrue(o, o.contains(s))
        val l = yazilar(ciz(VakitWidgetGenisProvider(), "genis$ek", 328, 340, ogleSonrasi))
        assertTrue(l, l.contains("25 Aralık Cuma"))
        val d = yazilar(ciz(DersWidgetProvider(), "ders$ek", 328, 220, ogleSonrasi))
        assertTrue(d, d.contains("361. sayfa") && d.contains("3 gün seri") && d.contains("Ders dinlet"))
        ciz(DersWidgetProvider(), "ders_kucuk$ek", 156, 150, ogleSonrasi)
        val q = yazilar(ciz(KuranWidgetProvider(), "kuran$ek", 156, 84, ogleSonrasi))
        assertTrue(q, q.contains("Mülk") && q.contains("562. sayfa"))
    }

    @Test fun acik() = hepsi("")

    @Test @Config(qualifiers = "+night") fun koyu() = hepsi("_koyu")

    @Test fun `yatsidan sonra yarinin imsaki gosterilir`() {
        kaydet()
        val y = yazilar(ciz(VakitWidgetKompaktProvider(), "gece", 156, 84, an(25, 23, 0)))
        assertTrue(y, y.contains("İmsak") && y.contains("06:45"))
    }

    @Test fun `veri yokken ne yapilacagi yazilir`() {
        for (w in WidgetYenileyici.turler) {
            val y = yazilar(ciz(w.value, "bos_${w.key}", 200, 100, an(25, 12, 0)))
            assertTrue(y, y.contains("dokun"))
        }
    }

    @Test fun `eski vakitler suresi bitince gosterilmez`() {
        kaydet()
        assertTrue(WidgetVerisi(c, an(30, 12, 0)).sonraki == null)
    }
}
