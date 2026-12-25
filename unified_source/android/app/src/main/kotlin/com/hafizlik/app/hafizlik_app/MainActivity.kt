package com.hafizlik.app.hafizlik_app

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val HEDEF = "hafizlik_hedef"
    }

    private var widgetKanali: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        widgetKanali = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hafizlik.app/widgets")
        widgetKanali!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "refresh" -> {
                    WidgetYenileyici.hepsi(applicationContext)
                    result.success(null)
                }
                // Uygulamayı açan widget dokunuşu; bir kez verilir.
                "acilis" -> {
                    result.success(intent?.getStringExtra(HEDEF))
                    intent?.removeExtra(HEDEF)
                }
                "ekle" -> result.success(widgetEkle(call.arguments as? String))
                else -> result.notImplemented()
            }
        }
        // Ders dinlerken ekran kapanırsa Android mikrofonu susturur.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hafizlik.app/ekran")
            .setMethodCallHandler { call, result ->
                if (call.method == "acikTut") {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val hedef = intent.getStringExtra(HEDEF) ?: return
        intent.removeExtra(HEDEF)
        widgetKanali?.invokeMethod("ac", hedef)
    }

    /** Ana ekrana ekleme penceresini açar; telefon desteklemiyorsa false. */
    private fun widgetEkle(tur: String?): Boolean {
        val w = WidgetYenileyici.turler[tur] ?: return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val m = AppWidgetManager.getInstance(this)
        return m.isRequestPinAppWidgetSupported &&
            m.requestPinAppWidget(ComponentName(this, w.javaClass), null, null)
    }
}
