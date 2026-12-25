package com.hafizlik.app.hafizlik_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** Uygulamanın kaydettiği bilgileri okur; uygulama kapalıyken de çalışır. */
internal class WidgetVerisi(context: Context, val simdi: Long = System.currentTimeMillis()) {
    class Vakit(val zaman: Long, val ad: String)
    class Ders(val sayfa: Int, val cuz: Int, val sure: String)

    private val kayit = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    /** Bugünden başlayarak yaklaşık bir aylık vakitler. */
    val vakitler: List<Vakit> = (kayit.getString("flutter.widget_zaman_cizelgesi", "") ?: "")
        .split("|").mapNotNull {
            val p = it.split(",")
            val z = p[0].toLongOrNull()
            if (z == null || p.size < 2) null else Vakit(z, p[1])
        }.sortedBy { it.zaman }

    val sonraki: Vakit? = vakitler.firstOrNull { it.zaman > simdi }

    /** Bugünün altı vakti. */
    val bugun: List<Vakit> = vakitler.filter { gun(it.zaman) == gun(simdi) }

    val ders: Ders? = (kayit.getString("flutter.widget_dersler", "") ?: "")
        .split("|").map { it.split(",") }
        .firstOrNull { it.size == 4 && it[0] == gun(simdi) }
        ?.let { Ders(it[1].toIntOrNull() ?: 0, it[2].toIntOrNull() ?: 0, it[3]) }

    private val okunan: Set<String> = try {
        val d = JSONArray(kayit.getString("flutter.tamamlanan_gunler", "[]"))
        (0 until d.length()).map { d.getString(it) }.toSet()
    } catch (_: Exception) {
        emptySet()
    }

    val bugunOkundu = gun(simdi) in okunan

    /** Üst üste okunan gün; bugün henüz okunmadıysa dünden sayılır. */
    val seri: Int = run {
        val c = takvim()
        if (gun(c.timeInMillis) !in okunan) c.add(Calendar.DAY_OF_MONTH, -1)
        var n = 0
        while (gun(c.timeInMillis) in okunan) {
            n++
            c.add(Calendar.DAY_OF_MONTH, -1)
        }
        n
    }

    /** Pazartesiden pazara: (okundu mu, bugün mü). */
    val hafta: List<Pair<Boolean, Boolean>> = run {
        val c = takvim()
        c.add(Calendar.DAY_OF_MONTH, -((c.get(Calendar.DAY_OF_WEEK) + 5) % 7))
        List(7) {
            val g = gun(c.timeInMillis)
            c.add(Calendar.DAY_OF_MONTH, 1)
            (g in okunan) to (g == gun(simdi))
        }
    }

    /** (sayfa, sure adı) */
    val kuran: Pair<String, String>? = (kayit.getString("flutter.widget_kuran", "") ?: "")
        .split(",").let { if (it.size == 2) it[0] to it[1] else null }

    private fun takvim() = Calendar.getInstance().apply {
        timeInMillis = simdi
        set(Calendar.HOUR_OF_DAY, 12)
    }

    companion object {
        fun gun(z: Long): String = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).format(Date(z))
        fun saat(z: Long): String = SimpleDateFormat("HH:mm", Locale.ROOT).format(Date(z))
        fun tarih(z: Long): String =
            SimpleDateFormat("d MMMM EEEE", Locale.forLanguageTag("tr")).format(Date(z))
    }
}

/** Bütün widget'ların ortak davranışı: yenileme, boyuta uyma, dokununca açma. */
abstract class HafizlikWidget : AppWidgetProvider() {
    internal abstract fun gorunum(
        context: Context, veri: WidgetVerisi, genislik: Int, yukseklik: Int): RemoteViews

    /** Boyut bilinmiyorsa kullanılacak genişlik ve yükseklik (dp). */
    protected abstract val varsayilanBoyut: Pair<Int, Int>

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val veri = WidgetVerisi(context)
        ids.forEach { guncelle(context, manager, it, veri) }
        WidgetYenileyici.sonrakiniKur(context, veri)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        guncelle(context, manager, id, WidgetVerisi(context))
    }

    internal fun guncelle(
        context: Context, manager: AppWidgetManager, id: Int, veri: WidgetVerisi) {
        val o = manager.getAppWidgetOptions(id)
        // Dik ekranda en dar genişlik ile en büyük yükseklik geçerlidir.
        val dik = context.resources.configuration.orientation != Configuration.ORIENTATION_LANDSCAPE
        val g = o.getInt(if (dik) AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
                         else AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH)
        val y = o.getInt(if (dik) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
                         else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
        manager.updateAppWidget(id, gorunum(context, veri,
            if (g > 0) g else varsayilanBoyut.first,
            if (y > 0) y else varsayilanBoyut.second))
    }

    protected fun bos(context: Context, baslik: String, aciklama: String, hedef: String) =
        RemoteViews(context.packageName, R.layout.widget_bos).apply {
            setTextViewText(R.id.bos_baslik, baslik)
            setTextViewText(R.id.bos_aciklama, aciklama)
            setOnClickPendingIntent(R.id.kok, acici(context, hedef))
        }

    companion object {
        /** Uygulamayı doğrudan [hedef] ekranında açar. */
        internal fun acici(context: Context, hedef: String): PendingIntent {
            val i = Intent(context, MainActivity::class.java)
                .setAction("com.hafizlik.app.AC_$hedef")
                .putExtra(MainActivity.HEDEF, hedef)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(context, 0, i,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
    }
}

/** Namaz vakitleri. Büyütülüp küçültüldükçe düzeni kendiliğinden değişir. */
open class VakitWidgetProvider : HafizlikWidget() {
    override val varsayilanBoyut get() = 320 to 150

    override fun gorunum(
        context: Context, veri: WidgetVerisi, genislik: Int, yukseklik: Int): RemoteViews {
        val sonraki = veri.sonraki ?: return bos(context, "Namaz vakitleri",
            "Vakitleri görmek için dokunun ve konumunuza izin verin.", "namaz")
        val kompakt = genislik < 230 || yukseklik < 120
        val liste = !kompakt && yukseklik >= 230
        val v = RemoteViews(context.packageName, when {
            kompakt -> R.layout.vakit_widget_kompakt
            liste -> R.layout.vakit_widget_genis
            else -> R.layout.vakit_widget
        })
        v.setTextViewText(R.id.sonraki_ad, sonraki.ad)
        v.setTextViewText(R.id.sonraki_saat, WidgetVerisi.saat(sonraki.zaman))
        v.setChronometer(R.id.geri_sayim,
            SystemClock.elapsedRealtime() + (sonraki.zaman - veri.simdi), "%s kaldı", true)
        v.setChronometerCountDown(R.id.geri_sayim, true)
        if (liste) v.setTextViewText(R.id.tarih, WidgetVerisi.tarih(veri.simdi))
        if (!kompakt) {
            v.removeAllViews(R.id.vakitler)
            for (x in veri.bugun) {
                val secili = x.zaman == sonraki.zaman
                val h = RemoteViews(context.packageName, when {
                    liste && secili -> R.layout.vakit_satir_secili
                    liste -> R.layout.vakit_satir
                    secili -> R.layout.vakit_sutun_secili
                    else -> R.layout.vakit_sutun
                })
                h.setTextViewText(R.id.ad, x.ad)
                h.setTextViewText(R.id.saat, WidgetVerisi.saat(x.zaman))
                v.addView(R.id.vakitler, h)
            }
        }
        v.setOnClickPendingIntent(R.id.kok, acici(context, "namaz"))
        return v
    }
}

class VakitWidgetKompaktProvider : VakitWidgetProvider() {
    override val varsayilanBoyut get() = 150 to 80
}

class VakitWidgetGenisProvider : VakitWidgetProvider() {
    override val varsayilanBoyut get() = 320 to 320
}

/** Bugünkü ders sayfası, haftanın günleri ve hızlı düğmeler. */
class DersWidgetProvider : HafizlikWidget() {
    override val varsayilanBoyut get() = 320 to 200

    override fun gorunum(
        context: Context, veri: WidgetVerisi, genislik: Int, yukseklik: Int): RemoteViews {
        val ders = veri.ders ?: return bos(context, "Bugünkü ders",
            "Dersinizi görmek için dokunup uygulamayı açın.", "calis")
        val v = RemoteViews(context.packageName, R.layout.ders_widget)
        v.setTextViewText(R.id.ders_baslik,
            if (veri.bugunOkundu) "Bugünkü ders tamamlandı" else "Bugünkü ders")
        v.setTextViewText(R.id.ders_sayfa, "${ders.sayfa}. sayfa")
        v.setTextViewText(R.id.ders_yer, "${ders.sure} · ${ders.cuz}. cüz")
        v.setTextViewText(R.id.seri, "${veri.seri} gün seri")
        v.setViewVisibility(R.id.seri,
            if (veri.seri > 0 && genislik >= 230) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.dugmeler, if (yukseklik >= 140) View.VISIBLE else View.GONE)
        // Dar boyda tek düğme kalır; widget'ın kendisi de çalışma sayfasını açar.
        v.setViewVisibility(R.id.calis, if (genislik >= 230) View.VISIBLE else View.GONE)
        v.removeAllViews(R.id.hafta)
        if (yukseklik >= 190) {
            val harfler = listOf("P", "S", "Ç", "P", "C", "C", "P")
            veri.hafta.forEachIndexed { i, (okundu, bugun) ->
                val g = RemoteViews(context.packageName, when {
                    okundu -> R.layout.ders_gun_dolu
                    bugun -> R.layout.ders_gun_bugun
                    else -> R.layout.ders_gun_bos
                })
                g.setTextViewText(R.id.harf, harfler[i])
                v.addView(R.id.hafta, g)
            }
        }
        v.setOnClickPendingIntent(R.id.kok, acici(context, "calis"))
        v.setOnClickPendingIntent(R.id.calis, acici(context, "calis"))
        v.setOnClickPendingIntent(R.id.dinlet, acici(context, "ders"))
        return v
    }
}

/** Kur'an okumaya kalınan sayfadan devam. */
class KuranWidgetProvider : HafizlikWidget() {
    override val varsayilanBoyut get() = 150 to 80

    override fun gorunum(
        context: Context, veri: WidgetVerisi, genislik: Int, yukseklik: Int): RemoteViews {
        val (sayfa, sure) = veri.kuran ?: return bos(context, "Kur'an oku",
            "Okumaya başlamak için dokunun.", "kuran")
        return RemoteViews(context.packageName, R.layout.kuran_widget).apply {
            setTextViewText(R.id.kuran_sure, sure)
            setTextViewText(R.id.kuran_sayfa, "$sayfa. sayfa")
            setOnClickPendingIntent(R.id.kok, acici(context, "kuran"))
        }
    }
}

object WidgetYenileyici {
    /** Uygulamanın kullandığı ad → widget. */
    val turler: Map<String, HafizlikWidget> = linkedMapOf(
        "kompakt" to VakitWidgetKompaktProvider(),
        "vakit" to VakitWidgetProvider(),
        "genis" to VakitWidgetGenisProvider(),
        "ders" to DersWidgetProvider(),
        "kuran" to KuranWidgetProvider(),
    )

    fun hepsi(context: Context) {
        val m = AppWidgetManager.getInstance(context)
        val veri = WidgetVerisi(context)
        for (w in turler.values) {
            m.getAppWidgetIds(ComponentName(context, w.javaClass))
                .forEach { w.guncelle(context, m, it, veri) }
        }
        sonrakiniKur(context, veri)
    }

    /**
     * Sıradaki vakitte veya gece yarısında yeniden çizilir. Telefonu
     * uyandırmaz: ekran kapalıysa, ekran açılınca yenilenir.
     */
    internal fun sonrakiniKur(context: Context, veri: WidgetVerisi) {
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(context, 2001,
            Intent(context, VakitWidgetRefreshReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val m = AppWidgetManager.getInstance(context)
        if (turler.values.none {
                m.getAppWidgetIds(ComponentName(context, it.javaClass)).isNotEmpty() }) {
            alarm.cancel(pi)
            return
        }
        val gece = Calendar.getInstance().apply {
            timeInMillis = veri.simdi
            add(Calendar.DAY_OF_MONTH, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 2)
        }.timeInMillis
        val hedef = minOf(gece, (veri.sonraki?.zaman ?: Long.MAX_VALUE - 1000) + 1000)
        alarm.setAndAllowWhileIdle(AlarmManager.RTC, hedef, pi)
    }
}

/** Zamanı gelen yenileme ile saat veya saat dilimi değişikliği. */
class VakitWidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = WidgetYenileyici.hepsi(context)
}
